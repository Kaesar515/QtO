#include "../../third_party/llama.cpp/include/llama.h"
#include "../../third_party/llama.cpp/common/common.h"
#include "../../third_party/llama.cpp/ggml/include/ggml-backend.h"
#include "../../third_party/llama.cpp/vendor/nlohmann/json.hpp"
#include "../../include/prompt_templates.h"
#include "llama_adapter.h"
#if defined(GGML_USE_VULKAN)
#include <vulkan/vulkan.h>
#endif
#ifdef __ANDROID__
#include <android/log.h>
#include <dlfcn.h>
#endif
#include <algorithm>
#include <atomic>
#include <chrono>
#include <cctype>
#include <cstdlib>
#include <functional>
#include <iomanip>
#include <iostream>
#include <mutex>
#include <sstream>
#include <string>
#include <thread>
#include <vector>

namespace ai_core {

void native_log_write_raw(const std::string& message);

namespace {

using json = nlohmann::json;

std::atomic<bool> g_cancel_active_inference{false};

bool should_abort_inference(void* data) {
    auto* flag = static_cast<std::atomic<bool>*>(data);
    return flag != nullptr && flag->load(std::memory_order_relaxed);
}

const char* note_json_grammar() {
    return R"gbnf(
root ::= object
value ::= object | array | string | number | "true" | "false" | "null"
object ::= "{" ws (string ws ":" ws value (ws "," ws string ws ":" ws value)*)? ws "}"
array ::= "[" ws (value (ws "," ws value)*)? ws "]"
string ::= "\"" ([^"\\] | "\\" (["\\/bfnrt] | "u" hex hex hex hex))* "\""
number ::= "-"? ([0-9] | [1-9] [0-9]*) ("." [0-9]+)? ([eE] [-+]? [0-9]+)?
ws ::= ([ \t\n\r])*
hex ::= [0-9a-fA-F]
)gbnf";
}

bool has_complete_json_object(const std::string& value) {
    bool in_string = false;
    bool escape_next = false;
    int depth = 0;
    bool saw_object = false;
    for (char ch : value) {
        if (escape_next) {
            escape_next = false;
            continue;
        }
        if (ch == '\\') {
            escape_next = true;
            continue;
        }
        if (ch == '"') {
            in_string = !in_string;
            continue;
        }
        if (in_string) {
            continue;
        }
        if (ch == '{') {
            depth++;
            saw_object = true;
        } else if (ch == '}') {
            depth--;
            if (saw_object && depth == 0) {
                try {
                    const json parsed = json::parse(value);
                    return parsed.is_object();
                } catch (...) {
                    return false;
                }
            }
        }
    }
    return false;
}

void ai_core_log(const char* level, const std::string& message) {
    const std::string formatted =
        std::string("[AiCore][") + level + "] " + message + "\n";
#ifdef __ANDROID__
    const int android_level = std::string(level) == "E"
        ? ANDROID_LOG_ERROR
        : (std::string(level) == "W" ? ANDROID_LOG_WARN : ANDROID_LOG_INFO);
    __android_log_print(android_level, "AiCore", "%s", message.c_str());
#else
    fprintf(stderr, "%s", formatted.c_str());
    fflush(stderr);
#endif
    native_log_write_raw(formatted);
}

void ai_core_info(const std::string& message) {
    ai_core_log("I", message);
}

void ai_core_warn(const std::string& message) {
    ai_core_log("W", message);
}

void log_registered_backends() {
    std::ostringstream buffer;
    buffer << "[AiCore] ggml backends:";
    const size_t reg_count = ggml_backend_reg_count();
    if (reg_count == 0) {
        buffer << " none";
    }
    for (size_t i = 0; i < reg_count; ++i) {
        const ggml_backend_reg_t reg = ggml_backend_reg_get(i);
        buffer << "\n  - "
               << (reg && ggml_backend_reg_name(reg) ? ggml_backend_reg_name(reg) : "unknown");
        if (reg) {
            buffer << " (devices=" << ggml_backend_reg_dev_count(reg) << ")";
        }
    }

    const size_t dev_count = ggml_backend_dev_count();
    buffer << "\n[AiCore] ggml devices:";
    if (dev_count == 0) {
        buffer << " none";
    }
    for (size_t i = 0; i < dev_count; ++i) {
        const ggml_backend_dev_t dev = ggml_backend_dev_get(i);
        const ggml_backend_reg_t reg = dev ? ggml_backend_dev_backend_reg(dev) : nullptr;
        buffer << "\n  - "
               << (dev && ggml_backend_dev_name(dev) ? ggml_backend_dev_name(dev) : "unknown")
               << " via "
               << (reg && ggml_backend_reg_name(reg) ? ggml_backend_reg_name(reg) : "unknown");
    }

    ai_core_info(buffer.str());
}

void ensure_ggml_backends_loaded() {
    static std::once_flag once;
    std::call_once(once, []() {
        ggml_backend_load_all();
        log_registered_backends();
    });
}

struct ParsedChatMessage {
    std::string role;
    std::string content;
};

struct ParsedChatPayload {
    std::string system_prompt;
    std::vector<ParsedChatMessage> conversation;
};

bool parse_chat_payload(const std::string& input, ParsedChatPayload& payload) {
    try {
        const json decoded = json::parse(input);
        if (!decoded.is_object()) {
            return false;
        }

        if (decoded.contains("system_prompt") && decoded.at("system_prompt").is_string()) {
            payload.system_prompt = decoded.at("system_prompt").get<std::string>();
        }

        if (!decoded.contains("conversation") || !decoded.at("conversation").is_array()) {
            return false;
        }

        for (const auto& entry : decoded.at("conversation")) {
            if (!entry.is_object()) {
                continue;
            }
            if (!entry.contains("role") || !entry.contains("content")) {
                continue;
            }
            if (!entry.at("role").is_string() || !entry.at("content").is_string()) {
                continue;
            }

            const std::string role = entry.at("role").get<std::string>();
            if (role != "system" && role != "user" && role != "assistant") {
                continue;
            }

            const std::string content = entry.at("content").get<std::string>();
            if (content.empty()) {
                continue;
            }

            payload.conversation.push_back({role, content});
        }

        return !payload.system_prompt.empty() || !payload.conversation.empty();
    } catch (...) {
        return false;
    }
}

std::string flatten_chat_payload(const ParsedChatPayload& payload) {
    std::ostringstream buffer;
    if (!payload.system_prompt.empty()) {
        buffer << "System:\n" << payload.system_prompt << "\n\n";
    }
    for (const auto& message : payload.conversation) {
        if (message.role == "assistant") {
            buffer << "Assistant:\n";
        } else if (message.role == "system") {
            buffer << "System:\n";
        } else {
            buffer << "User:\n";
        }
        buffer << message.content << "\n\n";
    }
    buffer << "Assistant:\n";
    return buffer.str();
}

std::string trim_copy(const std::string& value) {
    size_t start = 0;
    while (start < value.size() && std::isspace(static_cast<unsigned char>(value[start]))) {
        start++;
    }
    size_t end = value.size();
    while (end > start && std::isspace(static_cast<unsigned char>(value[end - 1]))) {
        end--;
    }
    return value.substr(start, end - start);
}

std::string basename_from_path(const std::string& path) {
    const size_t separator = path.find_last_of("/\\");
    if (separator == std::string::npos) {
        return path;
    }
    return path.substr(separator + 1);
}

int64_t parse_int64_or_default(const std::string& value, int64_t fallback) {
    if (value.empty()) {
        return fallback;
    }
    try {
        size_t consumed = 0;
        const int64_t parsed = std::stoll(value, &consumed, 10);
        if (consumed != value.size()) {
            return fallback;
        }
        return parsed;
    } catch (...) {
        return fallback;
    }
}

std::string llama_ftype_label_from_value(int64_t file_type) {
    if (file_type < 0) {
        return "unknown";
    }

    const bool guessed = (file_type & LLAMA_FTYPE_GUESSED) != 0;
    const auto ftype = static_cast<llama_ftype>(file_type & ~LLAMA_FTYPE_GUESSED);
    std::string label;
    switch (ftype) {
        case LLAMA_FTYPE_ALL_F32:
            label = "all F32";
            break;
        case LLAMA_FTYPE_MOSTLY_F16:
            label = "F16";
            break;
        case LLAMA_FTYPE_MOSTLY_BF16:
            label = "BF16";
            break;
        case LLAMA_FTYPE_MOSTLY_Q1_0:
            label = "Q1_0";
            break;
        case LLAMA_FTYPE_MOSTLY_Q4_0:
            label = "Q4_0";
            break;
        case LLAMA_FTYPE_MOSTLY_Q4_1:
            label = "Q4_1";
            break;
        case LLAMA_FTYPE_MOSTLY_Q5_0:
            label = "Q5_0";
            break;
        case LLAMA_FTYPE_MOSTLY_Q5_1:
            label = "Q5_1";
            break;
        case LLAMA_FTYPE_MOSTLY_Q8_0:
            label = "Q8_0";
            break;
        case LLAMA_FTYPE_MOSTLY_Q2_K:
            label = "Q2_K - Medium";
            break;
        case LLAMA_FTYPE_MOSTLY_Q2_K_S:
            label = "Q2_K - Small";
            break;
        case LLAMA_FTYPE_MOSTLY_Q3_K_S:
            label = "Q3_K - Small";
            break;
        case LLAMA_FTYPE_MOSTLY_Q3_K_M:
            label = "Q3_K - Medium";
            break;
        case LLAMA_FTYPE_MOSTLY_Q3_K_L:
            label = "Q3_K - Large";
            break;
        case LLAMA_FTYPE_MOSTLY_Q4_K_S:
            label = "Q4_K - Small";
            break;
        case LLAMA_FTYPE_MOSTLY_Q4_K_M:
            label = "Q4_K - Medium";
            break;
        case LLAMA_FTYPE_MOSTLY_Q5_K_S:
            label = "Q5_K - Small";
            break;
        case LLAMA_FTYPE_MOSTLY_Q5_K_M:
            label = "Q5_K - Medium";
            break;
        case LLAMA_FTYPE_MOSTLY_Q6_K:
            label = "Q6_K";
            break;
        case LLAMA_FTYPE_MOSTLY_IQ2_XXS:
            label = "IQ2_XXS";
            break;
        case LLAMA_FTYPE_MOSTLY_IQ2_XS:
            label = "IQ2_XS";
            break;
        case LLAMA_FTYPE_MOSTLY_IQ2_S:
            label = "IQ2_S";
            break;
        case LLAMA_FTYPE_MOSTLY_IQ2_M:
            label = "IQ2_M";
            break;
        case LLAMA_FTYPE_MOSTLY_IQ3_XS:
            label = "IQ3_XS";
            break;
        case LLAMA_FTYPE_MOSTLY_IQ3_XXS:
            label = "IQ3_XXS";
            break;
        case LLAMA_FTYPE_MOSTLY_IQ3_S:
            label = "IQ3_S";
            break;
        case LLAMA_FTYPE_MOSTLY_IQ3_M:
            label = "IQ3_M";
            break;
        case LLAMA_FTYPE_MOSTLY_IQ1_S:
            label = "IQ1_S";
            break;
        case LLAMA_FTYPE_MOSTLY_IQ1_M:
            label = "IQ1_M";
            break;
        case LLAMA_FTYPE_MOSTLY_IQ4_NL:
            label = "IQ4_NL";
            break;
        case LLAMA_FTYPE_MOSTLY_IQ4_XS:
            label = "IQ4_XS";
            break;
        case LLAMA_FTYPE_MOSTLY_TQ1_0:
            label = "TQ1_0";
            break;
        case LLAMA_FTYPE_MOSTLY_TQ2_0:
            label = "TQ2_0";
            break;
        case LLAMA_FTYPE_MOSTLY_MXFP4_MOE:
            label = "MXFP4 MoE";
            break;
        case LLAMA_FTYPE_MOSTLY_NVFP4:
            label = "NVFP4";
            break;
        default:
            label = "unknown";
            break;
    }

    if (guessed) {
        label += " (guessed)";
    }
    return label;
}

} // namespace

class LlamaAdapter {
public:
    LlamaAdapter() : model(nullptr), ctx(nullptr), loaded_model_size_mb(0.0) {
        llama_backend_init();
        ensure_ggml_backends_loaded();
    }

    ~LlamaAdapter() {
        unload_model();
        llama_backend_free();
    }

    void unload_model() {
        if (ctx) {
            llama_free(ctx);
            ctx = nullptr;
        }
        if (model) {
            llama_model_free(model);
            model = nullptr;
        }
        loaded_backend_type.clear();
        loaded_runtime_profile.clear();
        loaded_model_path.clear();
        loaded_model_basename.clear();
        loaded_model_architecture.clear();
        loaded_model_file_type = -1;
        loaded_model_file_type_label.clear();
        loaded_model_quantization_version = -1;
        loaded_model_param_count = 0;
        loaded_model_has_chat_template = false;
        loaded_model_size_mb = 0.0;
        loaded_vulkan_safety_mode = VulkanSafetyMode{};
    }

    bool load_model(
        const char* model_path,
        const char* backend_type,
        const char* runtime_profile = "standard"
    ) {
        last_error.clear();
        const std::string backend = backend_type ? backend_type : "llama_cpu";
        const std::string profile = runtime_profile ? runtime_profile : "standard";
        const BackendFlavor flavor = classify_backend(backend);
        ai_core_info(
            "load_model requested backend=" + backend +
            " profile=" + profile +
            " path=" + (model_path ? std::string(model_path) : std::string("<null>"))
        );

        if (flavor == BackendFlavor::unsupported) {
            last_error = "Requested backend is not available in this build.";
            ai_core_warn("load_model rejected: " + last_error);
            return false;
        }

        if (loaded_model_path == model_path &&
            loaded_backend_type == backend &&
            loaded_runtime_profile == profile &&
            ctx &&
            model) {
            ai_core_info("load_model reused existing model " + current_model_diagnostic_summary());
            return true;
        }

        const BackendSelection selection = inspect_backend(flavor);
        const bool blocked_for_model = should_block_vulkan_for_model(
            flavor,
            selection,
            model_path
        );
        if (!selection.built || !selection.available || !selection.compatible || blocked_for_model) {
            last_error = blocked_for_model
                ? vulkan_android_gemma4_reason()
                : selection.reason;
            ai_core_warn("load_model backend inspection failed: " + last_error);
            return false;
        }
        const VulkanSafetyMode safety_mode = resolve_vulkan_safety_mode(flavor, selection);
        apply_vulkan_safety_mode(flavor, safety_mode);

        {
            std::ostringstream buffer;
            buffer << "load_model using " << selection.devices.size()
                   << " device(s) for backend " << backend;
            for (size_t i = 0; i < selection.devices.size(); ++i) {
                const ggml_backend_dev_t dev = selection.devices[i];
                const ggml_backend_reg_t reg = dev ? ggml_backend_dev_backend_reg(dev) : nullptr;
                const std::string description = dev && ggml_backend_dev_description(dev)
                    ? ggml_backend_dev_description(dev)
                    : "";
                buffer << " | "
                       << (dev && ggml_backend_dev_name(dev) ? ggml_backend_dev_name(dev) : "unknown")
                       << " via "
                       << (reg && ggml_backend_reg_name(reg) ? ggml_backend_reg_name(reg) : "unknown");
                if (!description.empty()) {
                    buffer << " [" << description << "]";
                }
            }
            ai_core_info(buffer.str());
        }

        unload_model();

        std::vector<ggml_backend_dev_t> selected_devices = selection.devices;
        selected_devices.push_back(nullptr);

        llama_model_params mparams = llama_model_default_params();
        mparams.use_mmap = true;
        mparams.devices = selected_devices.data();
        mparams.n_gpu_layers = flavor == BackendFlavor::cpu ? 0 : -1;
        mparams.main_gpu = 0;
        mparams.split_mode = selected_devices.size() > 2
            ? LLAMA_SPLIT_MODE_LAYER
            : LLAMA_SPLIT_MODE_NONE;

        model = llama_model_load_from_file(model_path, mparams);
        if (!model) {
            last_error = "llama_model_load_from_file failed";
            ai_core_warn("load_model failed during llama_model_load_from_file");
            return false;
        }

        loaded_model_architecture = read_model_meta_string(model, "general.architecture");
        loaded_model_has_chat_template = llama_model_chat_template(model, nullptr) != nullptr;
        loaded_model_basename = basename_from_path(model_path ? std::string(model_path) : "");
        loaded_model_file_type = parse_int64_or_default(
            read_model_meta_string(model, "general.file_type"),
            -1
        );
        loaded_model_file_type_label = llama_ftype_label_from_value(loaded_model_file_type);
        loaded_model_quantization_version = parse_int64_or_default(
            read_model_meta_string(model, "general.quantization_version"),
            -1
        );
        loaded_model_param_count = llama_model_n_params(model);

        if (flavor == BackendFlavor::vulkan &&
            loaded_model_architecture == "gemma4" &&
            MINDFLOW_ANDROID_VULKAN_BF16_SHADERS_ENABLED == 0) {
            last_error = vulkan_android_gemma4_reason();
            ai_core_warn("load_model rejected after metadata inspection: " + last_error);
            unload_model();
            return false;
        }

        llama_context_params cparams = llama_context_default_params();
        const uint32_t hardware_threads = std::max(1u, std::thread::hardware_concurrency());
        const RuntimeTuning tuning = resolve_runtime_tuning(profile, hardware_threads, safety_mode);
        cparams.n_ctx = 1536;
        cparams.n_batch = tuning.batch_size;
        cparams.n_ubatch = tuning.batch_size;
        cparams.n_threads = tuning.generation_threads;
        cparams.n_threads_batch = tuning.batch_threads;
        cparams.offload_kqv = flavor != BackendFlavor::cpu;
        cparams.op_offload = flavor != BackendFlavor::cpu;
        cparams.flash_attn_type = tuning.disable_flash_attn
            ? LLAMA_FLASH_ATTN_TYPE_DISABLED
            : LLAMA_FLASH_ATTN_TYPE_AUTO;

        if (safety_mode.enabled) {
            std::ostringstream buffer;
            buffer << "load_model guarded Vulkan context configured label=" << safety_mode.label
                   << " n_batch=" << cparams.n_batch
                   << " n_ubatch=" << cparams.n_ubatch
                   << " flash_attn=" << llama_flash_attn_type_name(cparams.flash_attn_type);
            ai_core_warn(buffer.str());
        }

        ctx = llama_init_from_model(model, cparams);
        if (!ctx) {
            last_error = "llama_init_from_model failed";
            ai_core_warn("load_model failed during llama_init_from_model");
            return false;
        }

        loaded_backend_type = backend;
        loaded_runtime_profile = profile;
        loaded_model_path = model_path;
        loaded_model_size_mb = model_size_mb(model_path);
        loaded_vulkan_safety_mode = safety_mode;
        ai_core_info("load_model metadata " + current_model_diagnostic_summary());
        ai_core_info("load_model succeeded for backend=" + backend);
        return true;
    }

    bool set_runtime_profile(const char* runtime_profile) {
        const std::string profile = runtime_profile ? runtime_profile : "standard";
        loaded_runtime_profile = profile;
        if (!ctx) {
            return false;
        }

        const uint32_t hardware_threads = std::max(1u, std::thread::hardware_concurrency());
        const RuntimeTuning tuning = resolve_runtime_tuning(
            profile,
            hardware_threads,
            loaded_vulkan_safety_mode
        );
        llama_set_n_threads(ctx, tuning.generation_threads, tuning.batch_threads);
        return true;
    }

    std::string infer_note(const std::string& input_text) {
        if (!ctx || !model) {
            last_error = "Engine not initialized";
            return "{\"error\": \"Engine not initialized\"}";
        }

        last_error.clear();
        const std::string operation_mode = note_operation_mode_from_payload(input_text);
        std::string prompt = build_note_prompt(input_text, operation_mode);
        const int max_gen = note_max_gen_for_operation(operation_mode);
        const float temperature = operation_mode == "refine_only_note" ? 0.05f : 0.10f;
        return run_inference(
            prompt,
            JSON_RESPONSE_PREFIX,
            max_gen,
            true,
            nullptr,
            nullptr,
            true,
            temperature
        );
    }

    std::string infer_chat(const std::string& prompt_text) {
        if (!ctx || !model) {
            last_error = "Engine not initialized";
            return "{\"error\": \"Engine not initialized\"}";
        }

        last_error.clear();
        std::string prompt = build_chat_prompt(prompt_text);
        return run_inference(prompt, "", 192, false);
    }

    std::string infer_chat_stream(
        const std::string& prompt_text,
        const std::function<void(const std::string&)>& on_chunk
    ) {
        if (!ctx || !model) {
            last_error = "Engine not initialized";
            return "{\"error\": \"Engine not initialized\"}";
        }

        last_error.clear();
        std::string prompt = build_chat_prompt(prompt_text);
        return run_inference(prompt, "", 192, false, nullptr, on_chunk);
    }

    const char* last_error_c_str() const {
        return last_error.empty() ? nullptr : last_error.c_str();
    }

    static void request_global_cancel() {
        g_cancel_active_inference.store(true, std::memory_order_relaxed);
    }

    std::string probe_backend(const char* model_path, const char* backend_type) {
        const std::string backend = backend_type ? backend_type : "llama_cpu";
        const BackendFlavor flavor = classify_backend(backend);
        const double memory_mb = model_size_mb(model_path);

        if (flavor == BackendFlavor::unsupported) {
            return json{
                {"available", false},
                {"compatible", false},
                {"reason", "Requested backend is not available in this build."},
                {"memoryMb", 0},
                {"deviceMemoryMb", 0},
                {"deviceMemoryFreeMb", 0},
                {"deviceCount", 0},
                {"deviceNames", json::array()},
                {"deviceDescriptions", json::array()},
                {"deviceRegistries", json::array()},
            }.dump();
        }

        if (memory_mb <= 0.0) {
            return json{
                {"available", false},
                {"compatible", false},
                {"reason", "Model file was not found."},
                {"memoryMb", 0},
                {"deviceMemoryMb", 0},
                {"deviceMemoryFreeMb", 0},
                {"deviceCount", 0},
                {"deviceNames", json::array()},
                {"deviceDescriptions", json::array()},
                {"deviceRegistries", json::array()},
            }.dump();
        }

        const BackendSelection selection = inspect_backend(flavor);
        const bool blocked_for_model = should_block_vulkan_for_model(
            flavor,
            selection,
            model_path
        );
        const bool compatible = selection.compatible && !blocked_for_model;
        const std::string reason = blocked_for_model
            ? vulkan_android_gemma4_reason()
            : selection.reason;
        return json{
            {"available", selection.available},
            {"compatible", compatible},
            {"reason", reason},
            {"memoryMb", memory_mb},
            {"deviceMemoryMb", bytes_to_mb(selection.memory_total_bytes)},
            {"deviceMemoryFreeMb", bytes_to_mb(selection.memory_free_bytes)},
            {"deviceCount", selection.devices.size()},
            {"deviceNames", selection.device_names},
            {"deviceDescriptions", selection.device_descriptions},
            {"deviceRegistries", selection.device_registries},
        }.dump();
    }

    std::string benchmark_backend(
        const char* prompt_text,
        const char* operation_mode,
        int max_gen_tokens
    ) {
        if (!ctx || !model) {
            last_error = "Engine not initialized";
            return "{\"success\":false,\"error\":\"Engine not initialized\"}";
        }

        BenchmarkStats stats;
        const std::string operation =
            operation_mode ? std::string(operation_mode) : std::string("chat");
        const std::string input =
            prompt_text ? std::string(prompt_text) : std::string();
        const std::string prompt = operation == "chat"
            ? build_chat_prompt(input)
            : build_note_prompt(input, operation);
        ai_core_info(
            "benchmark_backend start " + current_model_diagnostic_summary() +
            " operation_mode=" + operation +
            " input_chars=" + std::to_string(input.size()) +
            " prompt_chars=" + std::to_string(prompt.size()) +
            " max_gen_tokens=" + std::to_string(max_gen_tokens)
        );
        const std::string response = run_inference(
            prompt,
            "",
            max_gen_tokens,
            false,
            &stats
        );
        const bool empty_but_timed = response.empty() &&
            last_error == "Model returned empty response";
        if (empty_but_timed) {
            last_error.clear();
        }

        std::ostringstream buffer;
        buffer << "{\"success\":"
               << ((response.empty() && !empty_but_timed) ? "false" : "true")
               << ",\"promptMs\":" << stats.prompt_ms
               << ",\"firstTokenMs\":" << stats.first_token_ms
               << ",\"decodeMsPerToken\":" << stats.decode_ms_per_token
               << ",\"generatedTokens\":" << stats.generated_tokens
               << ",\"totalMs\":" << stats.total_ms
               << ",\"memoryMb\":" << loaded_model_size_mb
               << ",\"inputChars\":" << input.size()
               << ",\"promptChars\":" << prompt.size()
               << ",\"operationMode\":\"" << escape_json(operation) << "\"";
        if (response.empty() && !empty_but_timed) {
            ai_core_warn(
                "benchmark_backend failed error=" +
                (last_error.empty() ? std::string("Benchmark failed") : last_error)
            );
            buffer << ",\"error\":\""
                   << escape_json(last_error.empty() ? "Benchmark failed" : last_error)
                   << "\"";
        }
        buffer << "}";
        ai_core_info(
            "benchmark_backend done generated_tokens=" + std::to_string(stats.generated_tokens) +
            " total_ms=" + std::to_string(stats.total_ms) +
            " response_chars=" + std::to_string(response.size())
        );
        return buffer.str();
    }

private:
    enum class BackendFlavor {
        cpu,
        vulkan,
        hexagon,
        unsupported,
    };

    struct BackendSelection {
        bool built = false;
        bool available = false;
        bool compatible = false;
        std::string reason;
        std::vector<ggml_backend_dev_t> devices;
        std::vector<std::string> device_names;
        std::vector<std::string> device_descriptions;
        std::vector<std::string> device_registries;
        size_t memory_free_bytes = 0;
        size_t memory_total_bytes = 0;
    };

    struct RuntimeTuning {
        int generation_threads;
        int batch_threads;
        int batch_size;
        bool disable_flash_attn = false;
    };

    enum class AndroidGpuFamily {
        unknown,
        adreno,
        xclipse,
        mali,
        other,
    };

    struct VulkanSafetyMode {
        bool enabled = false;
        bool disable_integer_dot_product = false;
        bool disable_mmvq = false;
        bool disable_coopmat = false;
        bool disable_coopmat2 = false;
        bool disable_fusion = false;
        bool disable_async = false;
        int batch_size_cap = 0;
        bool disable_flash_attn = false;
        std::string label;
    };

    static RuntimeTuning resolve_runtime_tuning(
        const std::string& profile,
        uint32_t hardware_threads,
        const VulkanSafetyMode& safety_mode
    ) {
        int batch_size = 128;
        if (profile == "background_low_impact") {
            const int thread_count = static_cast<int>(
                std::max(1u, std::min(2u, std::max(1u, hardware_threads / 4)))
            );
            batch_size = 48;
            if (safety_mode.batch_size_cap > 0) {
                batch_size = std::min(batch_size, safety_mode.batch_size_cap);
            }
            return RuntimeTuning{
                thread_count,
                thread_count,
                batch_size,
                safety_mode.disable_flash_attn,
            };
        }

        const int thread_count = static_cast<int>(
            std::max(2u, std::min(8u, hardware_threads))
        );
        if (safety_mode.batch_size_cap > 0) {
            batch_size = std::min(batch_size, safety_mode.batch_size_cap);
        }
        return RuntimeTuning{
            thread_count,
            thread_count,
            batch_size,
            safety_mode.disable_flash_attn,
        };
    }

    struct BenchmarkStats {
        int prompt_ms = 0;
        int first_token_ms = 0;
        double decode_ms_per_token = 0.0;
        int generated_tokens = 0;
        int total_ms = 0;
    };

    static BackendFlavor classify_backend(const std::string& backend) {
        if (backend == "llama_cpu") {
            return BackendFlavor::cpu;
        }
        if (backend == "llama_vulkan") {
            return BackendFlavor::vulkan;
        }
        if (backend == "android_qnn_npu") {
            return BackendFlavor::hexagon;
        }
        return BackendFlavor::unsupported;
    }

    static std::string backend_not_built_reason(BackendFlavor backend) {
        switch (backend) {
            case BackendFlavor::vulkan:
                return "Vulkan inference is not built into this app.";
            case BackendFlavor::hexagon:
                return "Qualcomm Hexagon / QNN inference is not built into this app.";
            case BackendFlavor::cpu:
                return "CPU inference is available.";
            case BackendFlavor::unsupported:
            default:
                return "Requested backend is not available in this build.";
        }
    }

    #if defined(GGML_USE_VULKAN)
    static std::string format_vulkan_version(uint32_t version) {
        if (version == 0) {
            return "unknown";
        }
        std::ostringstream buffer;
        buffer << VK_API_VERSION_MAJOR(version) << '.'
               << VK_API_VERSION_MINOR(version) << '.'
               << VK_API_VERSION_PATCH(version);
        return buffer.str();
    }

    static const char* vulkan_result_label(VkResult result) {
        switch (result) {
            case VK_SUCCESS:
                return "VK_SUCCESS";
            case VK_NOT_READY:
                return "VK_NOT_READY";
            case VK_TIMEOUT:
                return "VK_TIMEOUT";
            case VK_EVENT_SET:
                return "VK_EVENT_SET";
            case VK_EVENT_RESET:
                return "VK_EVENT_RESET";
            case VK_INCOMPLETE:
                return "VK_INCOMPLETE";
            case VK_ERROR_OUT_OF_HOST_MEMORY:
                return "VK_ERROR_OUT_OF_HOST_MEMORY";
            case VK_ERROR_OUT_OF_DEVICE_MEMORY:
                return "VK_ERROR_OUT_OF_DEVICE_MEMORY";
            case VK_ERROR_INITIALIZATION_FAILED:
                return "VK_ERROR_INITIALIZATION_FAILED";
            case VK_ERROR_DEVICE_LOST:
                return "VK_ERROR_DEVICE_LOST";
            case VK_ERROR_MEMORY_MAP_FAILED:
                return "VK_ERROR_MEMORY_MAP_FAILED";
            case VK_ERROR_LAYER_NOT_PRESENT:
                return "VK_ERROR_LAYER_NOT_PRESENT";
            case VK_ERROR_EXTENSION_NOT_PRESENT:
                return "VK_ERROR_EXTENSION_NOT_PRESENT";
            case VK_ERROR_FEATURE_NOT_PRESENT:
                return "VK_ERROR_FEATURE_NOT_PRESENT";
            case VK_ERROR_INCOMPATIBLE_DRIVER:
                return "VK_ERROR_INCOMPATIBLE_DRIVER";
            case VK_ERROR_TOO_MANY_OBJECTS:
                return "VK_ERROR_TOO_MANY_OBJECTS";
            case VK_ERROR_FORMAT_NOT_SUPPORTED:
                return "VK_ERROR_FORMAT_NOT_SUPPORTED";
            case VK_ERROR_SURFACE_LOST_KHR:
                return "VK_ERROR_SURFACE_LOST_KHR";
            case VK_ERROR_NATIVE_WINDOW_IN_USE_KHR:
                return "VK_ERROR_NATIVE_WINDOW_IN_USE_KHR";
            default:
                return "VK_ERROR_UNKNOWN";
        }
    }
    #endif

    static std::string diagnose_android_vulkan_unavailable_reason() {
#if defined(__ANDROID__) && defined(GGML_USE_VULKAN)
        void* vulkan_loader = dlopen("libvulkan.so", RTLD_NOW | RTLD_LOCAL);
        if (vulkan_loader == nullptr) {
            return "Android Vulkan loader libvulkan.so is unavailable.";
        }

        const auto get_instance_proc_addr =
            reinterpret_cast<PFN_vkGetInstanceProcAddr>(
                dlsym(vulkan_loader, "vkGetInstanceProcAddr")
            );
        if (get_instance_proc_addr == nullptr) {
            dlclose(vulkan_loader);
            return "Android Vulkan loader is missing vkGetInstanceProcAddr.";
        }

        auto close_loader = [&]() {
            if (vulkan_loader != nullptr) {
                dlclose(vulkan_loader);
                vulkan_loader = nullptr;
            }
        };

        uint32_t instance_version = VK_API_VERSION_1_0;
        const auto enumerate_instance_version =
            reinterpret_cast<PFN_vkEnumerateInstanceVersion>(
                get_instance_proc_addr(nullptr, "vkEnumerateInstanceVersion")
            );
        if (enumerate_instance_version != nullptr) {
            if (enumerate_instance_version(&instance_version) != VK_SUCCESS) {
                instance_version = VK_API_VERSION_1_0;
            }
        }

        if (instance_version < VK_API_VERSION_1_2) {
            close_loader();
            return "This phone exposes Vulkan " +
                format_vulkan_version(instance_version) +
                ", but the current llama.cpp Android Vulkan runtime requires Vulkan 1.2 or newer.";
        }

        VkApplicationInfo app_info{};
        app_info.sType = VK_STRUCTURE_TYPE_APPLICATION_INFO;
        app_info.pApplicationName = "mindflow-vulkan-probe";
        app_info.applicationVersion = 1;
        app_info.pEngineName = "mindflow-ai";
        app_info.engineVersion = 1;
        app_info.apiVersion = instance_version;

        VkInstanceCreateInfo create_info{};
        create_info.sType = VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO;
        create_info.pApplicationInfo = &app_info;

        const auto create_instance =
            reinterpret_cast<PFN_vkCreateInstance>(
                get_instance_proc_addr(nullptr, "vkCreateInstance")
            );
        if (create_instance == nullptr) {
            close_loader();
            return "Android Vulkan loader is missing vkCreateInstance.";
        }

        VkInstance instance = VK_NULL_HANDLE;
        const VkResult create_result =
            create_instance(&create_info, nullptr, &instance);
        if (create_result != VK_SUCCESS || instance == VK_NULL_HANDLE) {
            close_loader();
            return "Android Vulkan instance creation failed with " +
                std::string(vulkan_result_label(create_result)) + ".";
        }

        const auto destroy_instance =
            reinterpret_cast<PFN_vkDestroyInstance>(
                get_instance_proc_addr(instance, "vkDestroyInstance")
            );
        const auto enumerate_physical_devices =
            reinterpret_cast<PFN_vkEnumeratePhysicalDevices>(
                get_instance_proc_addr(instance, "vkEnumeratePhysicalDevices")
            );
        const auto get_physical_device_properties =
            reinterpret_cast<PFN_vkGetPhysicalDeviceProperties>(
                get_instance_proc_addr(instance, "vkGetPhysicalDeviceProperties")
            );

        auto cleanup_instance = [&]() {
            if (destroy_instance != nullptr && instance != VK_NULL_HANDLE) {
                destroy_instance(instance, nullptr);
                instance = VK_NULL_HANDLE;
            }
            close_loader();
        };

        if (enumerate_physical_devices == nullptr ||
            get_physical_device_properties == nullptr ||
            destroy_instance == nullptr) {
            cleanup_instance();
            return "Android Vulkan loader did not expose the required instance entry points.";
        }

        std::string fallback_reason =
            "Android reports Vulkan, but the current llama.cpp Vulkan backend did not register a usable GPU on this phone.";

        uint32_t device_count = 0;
        const VkResult enumerate_result =
            enumerate_physical_devices(instance, &device_count, nullptr);
        if (enumerate_result != VK_SUCCESS) {
            fallback_reason =
                "Android Vulkan device enumeration failed with " +
                std::string(vulkan_result_label(enumerate_result)) + ".";
            cleanup_instance();
            return fallback_reason;
        }

        if (device_count == 0) {
            cleanup_instance();
            return "Android reports no Vulkan physical devices to the app.";
        }

        std::vector<VkPhysicalDevice> devices(device_count);
        const VkResult list_result = enumerate_physical_devices(
            instance,
            &device_count,
            devices.data()
        );
        if (list_result != VK_SUCCESS) {
            fallback_reason =
                "Android Vulkan device enumeration failed with " +
                std::string(vulkan_result_label(list_result)) + ".";
            cleanup_instance();
            return fallback_reason;
        }

        uint32_t best_device_version = 0;
        std::vector<std::string> non_cpu_names;
        for (const VkPhysicalDevice device : devices) {
            VkPhysicalDeviceProperties props{};
            get_physical_device_properties(device, &props);
            if (props.deviceType == VK_PHYSICAL_DEVICE_TYPE_CPU) {
                continue;
            }
            non_cpu_names.emplace_back(props.deviceName);
            if (props.apiVersion > best_device_version) {
                best_device_version = props.apiVersion;
            }
        }

        cleanup_instance();

        if (non_cpu_names.empty()) {
            return "Android reports Vulkan devices, but only CPU-class Vulkan devices are exposed to the app.";
        }

        std::ostringstream names;
        for (size_t i = 0; i < non_cpu_names.size(); ++i) {
            if (i > 0) {
                names << ", ";
            }
            names << non_cpu_names[i];
        }

        if (best_device_version < VK_API_VERSION_1_2) {
            return "Android reports Vulkan " +
                format_vulkan_version(best_device_version) +
                " on " + names.str() +
                ", but the current llama.cpp Android Vulkan runtime requires Vulkan 1.2 or newer.";
        }

        return "Android reports Vulkan on " + names.str() +
            ", but the current llama.cpp Vulkan backend still could not register a usable GPU. The driver/runtime is likely incompatible with the current backend on this phone.";
#else
        return "No Vulkan-capable device is available for llama.cpp on this phone.";
#endif
    }

    static std::string backend_unavailable_reason(BackendFlavor backend) {
        switch (backend) {
            case BackendFlavor::vulkan:
                return diagnose_android_vulkan_unavailable_reason();
            case BackendFlavor::hexagon:
                return "No Qualcomm Hexagon / HTP device is available for this build on this phone.";
            case BackendFlavor::cpu:
                return "CPU inference is not available.";
            case BackendFlavor::unsupported:
            default:
                return "Requested backend is not available in this build.";
        }
    }

    static std::string backend_available_reason(BackendFlavor backend) {
        switch (backend) {
            case BackendFlavor::vulkan:
                return "Vulkan acceleration is available.";
            case BackendFlavor::hexagon:
                return "Qualcomm Hexagon / QNN acceleration is available.";
            case BackendFlavor::cpu:
                return "CPU inference is available.";
            case BackendFlavor::unsupported:
            default:
                return "Requested backend is not available in this build.";
        }
    }

    static std::string to_lower_copy(const std::string& input) {
        std::string output = input;
        std::transform(
            output.begin(),
            output.end(),
            output.begin(),
            [](unsigned char ch) { return static_cast<char>(std::tolower(ch)); }
        );
        return output;
    }

    static bool model_filename_looks_like_gemma4(const char* model_path) {
        if (!model_path || model_path[0] == '\0') {
            return false;
        }
        const std::string basename = to_lower_copy(
            basename_from_path(std::string(model_path))
        );
        return basename.find("gemma-4") != std::string::npos ||
            basename.find("gemma4") != std::string::npos;
    }

    static std::string vulkan_android_gemma4_reason() {
        return "Vulkan is disabled for Gemma 4 on Android because this build does not currently ship the BF16 shader variants that Gemma 4 reaches during decode. CPU fallback is required for stability.";
    }

    static void set_process_env_flag(const char* key, bool enabled) {
        if (!key || key[0] == '\0') {
            return;
        }
#if defined(_WIN32)
        _putenv_s(key, enabled ? "1" : "");
#else
        if (enabled) {
            setenv(key, "1", 1);
        } else {
            unsetenv(key);
        }
#endif
    }

    static AndroidGpuFamily detect_android_gpu_family(const BackendSelection& selection) {
#ifdef __ANDROID__
        std::ostringstream fingerprint_stream;
        for (const auto& item : selection.device_names) {
            fingerprint_stream << item << ' ';
        }
        for (const auto& item : selection.device_descriptions) {
            fingerprint_stream << item << ' ';
        }
        for (const auto& item : selection.device_registries) {
            fingerprint_stream << item << ' ';
        }
        const std::string fingerprint = to_lower_copy(fingerprint_stream.str());
        if (fingerprint.find("xclipse") != std::string::npos ||
            (fingerprint.find("samsung") != std::string::npos &&
             fingerprint.find("amd") != std::string::npos)) {
            return AndroidGpuFamily::xclipse;
        }
        if (fingerprint.find("mali") != std::string::npos ||
            fingerprint.find("immortalis") != std::string::npos ||
            fingerprint.find("valhall") != std::string::npos ||
            fingerprint.find("bifrost") != std::string::npos) {
            return AndroidGpuFamily::mali;
        }
        if (fingerprint.find("adreno") != std::string::npos ||
            fingerprint.find("qualcomm") != std::string::npos ||
            fingerprint.find("snapdragon") != std::string::npos ||
            fingerprint.find("turnip") != std::string::npos) {
            return AndroidGpuFamily::adreno;
        }
        if (!fingerprint.empty()) {
            return AndroidGpuFamily::other;
        }
#endif
        return AndroidGpuFamily::unknown;
    }

    static const char* android_gpu_family_label(AndroidGpuFamily family) {
        switch (family) {
            case AndroidGpuFamily::adreno:
                return "adreno";
            case AndroidGpuFamily::xclipse:
                return "xclipse";
            case AndroidGpuFamily::mali:
                return "mali";
            case AndroidGpuFamily::other:
                return "other";
            case AndroidGpuFamily::unknown:
            default:
                return "unknown";
        }
    }

    static bool should_block_vulkan_for_model(
        BackendFlavor backend,
        const BackendSelection& selection,
        const char* model_path
    ) {
#ifdef __ANDROID__
        GGML_UNUSED(selection);
        if (backend != BackendFlavor::vulkan) {
            return false;
        }
        return model_filename_looks_like_gemma4(model_path) &&
            MINDFLOW_ANDROID_VULKAN_BF16_SHADERS_ENABLED == 0;
#else
        GGML_UNUSED(backend);
        GGML_UNUSED(selection);
        GGML_UNUSED(model_path);
        return false;
#endif
    }

    static VulkanSafetyMode resolve_vulkan_safety_mode(
        BackendFlavor flavor,
        const BackendSelection& selection
    ) {
        VulkanSafetyMode mode;
#ifdef __ANDROID__
        if (flavor != BackendFlavor::vulkan) {
            return mode;
        }

        const AndroidGpuFamily family = detect_android_gpu_family(selection);
        if (family == AndroidGpuFamily::xclipse || family == AndroidGpuFamily::mali) {
            mode.enabled = true;
            mode.disable_integer_dot_product = true;
            mode.disable_mmvq = true;
            mode.disable_coopmat = true;
            mode.disable_coopmat2 = true;
            mode.disable_fusion = true;
            mode.disable_async = true;
            mode.batch_size_cap = 64;
            mode.disable_flash_attn = true;
            mode.label = std::string("android_guarded_vulkan_") +
                android_gpu_family_label(family);
        }
#else
        GGML_UNUSED(flavor);
        GGML_UNUSED(selection);
#endif
        return mode;
    }

    static void apply_vulkan_safety_mode(
        BackendFlavor flavor,
        const VulkanSafetyMode& mode
    ) {
        if (flavor != BackendFlavor::vulkan) {
            return;
        }

        set_process_env_flag("GGML_VK_DISABLE_INTEGER_DOT_PRODUCT", mode.disable_integer_dot_product);
        set_process_env_flag("GGML_VK_DISABLE_MMVQ", mode.disable_mmvq);
        set_process_env_flag("GGML_VK_DISABLE_COOPMAT", mode.disable_coopmat);
        set_process_env_flag("GGML_VK_DISABLE_COOPMAT2", mode.disable_coopmat2);
        set_process_env_flag("GGML_VK_DISABLE_FUSION", mode.disable_fusion);
        set_process_env_flag("GGML_VK_DISABLE_ASYNC", mode.disable_async);

        if (mode.enabled) {
            std::ostringstream buffer;
            buffer << "apply_vulkan_safety_mode enabled label=" << mode.label
                   << " flags=["
                   << "disable_integer_dot_product="
                   << (mode.disable_integer_dot_product ? "true" : "false")
                   << ", disable_mmvq=" << (mode.disable_mmvq ? "true" : "false")
                   << ", disable_coopmat=" << (mode.disable_coopmat ? "true" : "false")
                   << ", disable_coopmat2=" << (mode.disable_coopmat2 ? "true" : "false")
                   << ", disable_fusion=" << (mode.disable_fusion ? "true" : "false")
                   << ", disable_async=" << (mode.disable_async ? "true" : "false")
                   << ", batch_cap=" << mode.batch_size_cap
                   << ", flash_attn_disabled="
                   << (mode.disable_flash_attn ? "true" : "false")
                   << "]";
            ai_core_warn(buffer.str());
        }
    }

    static bool is_backend_compiled(BackendFlavor backend) {
        switch (backend) {
            case BackendFlavor::cpu:
                return true;
            case BackendFlavor::vulkan:
#ifdef GGML_USE_VULKAN
                return true;
#else
                return false;
#endif
            case BackendFlavor::hexagon:
#ifdef GGML_USE_HEXAGON
                return true;
#else
                return false;
#endif
            case BackendFlavor::unsupported:
            default:
                return false;
        }
    }

    static bool device_matches_backend(
        ggml_backend_dev_t device,
        BackendFlavor backend
    ) {
        if (!device) {
            return false;
        }

        const ggml_backend_reg_t reg = ggml_backend_dev_backend_reg(device);
        const std::string reg_name = to_lower_copy(
            reg && ggml_backend_reg_name(reg) ? ggml_backend_reg_name(reg) : ""
        );
        const std::string device_name = to_lower_copy(
            ggml_backend_dev_name(device) ? ggml_backend_dev_name(device) : ""
        );
        const std::string description = to_lower_copy(
            ggml_backend_dev_description(device)
                ? ggml_backend_dev_description(device)
                : ""
        );

        switch (backend) {
            case BackendFlavor::cpu:
                return ggml_backend_dev_type(device) == GGML_BACKEND_DEVICE_TYPE_CPU;
            case BackendFlavor::vulkan:
                return reg_name.find("vulkan") != std::string::npos ||
                    device_name.find("vulkan") != std::string::npos ||
                    description.find("vulkan") != std::string::npos;
            case BackendFlavor::hexagon:
                return reg_name.find("htp") != std::string::npos ||
                    reg_name.find("hex") != std::string::npos ||
                    device_name.find("htp") != std::string::npos ||
                    device_name.find("hexagon") != std::string::npos ||
                    device_name.find("qnn") != std::string::npos ||
                    description.find("htp") != std::string::npos ||
                    description.find("hexagon") != std::string::npos ||
                    description.find("qnn") != std::string::npos;
            case BackendFlavor::unsupported:
            default:
                return false;
        }
    }

    static BackendSelection inspect_backend(BackendFlavor backend) {
        BackendSelection selection;
        selection.built = is_backend_compiled(backend);
        if (!selection.built) {
            selection.reason = backend_not_built_reason(backend);
            return selection;
        }

        const size_t device_count = ggml_backend_dev_count();
        for (size_t index = 0; index < device_count; ++index) {
            ggml_backend_dev_t device = ggml_backend_dev_get(index);
            if (!device_matches_backend(device, backend)) {
                continue;
            }

            selection.devices.push_back(device);
            const ggml_backend_reg_t reg = ggml_backend_dev_backend_reg(device);
            selection.device_names.push_back(
                ggml_backend_dev_name(device) ? ggml_backend_dev_name(device) : ""
            );
            selection.device_descriptions.push_back(
                ggml_backend_dev_description(device)
                    ? ggml_backend_dev_description(device)
                    : ""
            );
            selection.device_registries.push_back(
                reg && ggml_backend_reg_name(reg) ? ggml_backend_reg_name(reg) : ""
            );
            size_t device_free = 0;
            size_t device_total = 0;
            ggml_backend_dev_memory(device, &device_free, &device_total);
            selection.memory_free_bytes += device_free;
            selection.memory_total_bytes += device_total;
        }

        selection.available = !selection.devices.empty();
        selection.compatible = selection.available;
        selection.reason = selection.available
            ? backend_available_reason(backend)
            : backend_unavailable_reason(backend);
        {
            std::ostringstream buffer;
            buffer << "inspect_backend result backend=";
            switch (backend) {
                case BackendFlavor::cpu:
                    buffer << "llama_cpu";
                    break;
                case BackendFlavor::vulkan:
                    buffer << "llama_vulkan";
                    break;
                case BackendFlavor::hexagon:
                    buffer << "android_qnn_npu";
                    break;
                case BackendFlavor::unsupported:
                default:
                    buffer << "unsupported";
                    break;
            }
            buffer << " built=" << (selection.built ? "true" : "false")
                   << " available=" << (selection.available ? "true" : "false")
                   << " compatible=" << (selection.compatible ? "true" : "false")
                   << " devices=" << selection.devices.size()
                   << " reason=" << selection.reason;
            ai_core_info(buffer.str());
        }
        return selection;
    }

    std::string run_inference(
        const std::string& prompt,
        const std::string& response_prefix,
        int max_gen,
        bool wrap_generation_errors_in_json,
        BenchmarkStats* stats = nullptr,
        const std::function<void(const std::string&)>& on_chunk = nullptr,
        bool constrain_json = false,
        float temperature = 0.70f
    ) {
        const auto total_start = std::chrono::steady_clock::now();
        g_cancel_active_inference.store(false, std::memory_order_relaxed);
        if (ctx) {
            llama_set_abort_callback(ctx, should_abort_inference, &g_cancel_active_inference);
        }
        auto clear_inference_state = [&]() {
            if (ctx) {
                llama_memory_clear(llama_get_memory(ctx), false);
                llama_set_abort_callback(ctx, nullptr, nullptr);
            }
        };
        auto cancelled_response = [&]() -> std::string {
            last_error = "Inference cancelled";
            ai_core_warn("run_inference cancelled during prompt ingestion");
            clear_inference_state();
            return wrap_generation_errors_in_json
                ? "{\"stage\":\"cancelled\",\"error\":\"Inference cancelled\"}"
                : "";
        };
        ai_core_info(
            "run_inference start " + current_model_diagnostic_summary() +
            " prompt_chars=" + std::to_string(prompt.size()) +
            " max_gen=" + std::to_string(max_gen) +
            " wrap_generation_errors=" +
            (wrap_generation_errors_in_json ? std::string("true") : std::string("false"))
        );
        const struct llama_vocab* vocab = llama_model_get_vocab(model);

        std::vector<llama_token> tokens(prompt.size() + 2);
        int n_tokens = llama_tokenize(
            vocab,
            prompt.c_str(),
            prompt.size(),
            tokens.data(),
            tokens.size(),
            true,
            true
        );
        if (n_tokens < 0) {
            tokens.resize(-n_tokens);
            n_tokens = llama_tokenize(
                vocab,
                prompt.c_str(),
                prompt.size(),
                tokens.data(),
                tokens.size(),
                true,
                true
            );
        }
        if (n_tokens < 0) {
            last_error = "llama_tokenize failed";
            clear_inference_state();
            return wrap_generation_errors_in_json
                ? "{\"error\": \"Failed to tokenize prompt\"}"
                : "";
        }
        tokens.resize(n_tokens);

        const uint32_t n_ctx_limit = llama_n_ctx(ctx);
        if (tokens.size() > n_ctx_limit - 4) {
            tokens.erase(tokens.begin(), tokens.begin() + (tokens.size() - (n_ctx_limit - 4)));
        }

        llama_memory_clear(llama_get_memory(ctx), false);

        native_log_write_raw(
            std::string("[CORE] Tokens: ") + std::to_string(tokens.size()) + "\n"
        );

        const uint32_t prompt_batch_size = std::max<uint32_t>(1, llama_n_batch(ctx));
        const auto prompt_start = std::chrono::steady_clock::now();
        for (size_t offset = 0; offset < tokens.size(); offset += prompt_batch_size) {
            if (g_cancel_active_inference.load(std::memory_order_relaxed)) {
                return cancelled_response();
            }
            const size_t chunk_size = std::min<size_t>(prompt_batch_size, tokens.size() - offset);
            llama_batch prompt_batch = llama_batch_get_one(tokens.data() + offset, chunk_size);
            if (llama_decode(ctx, prompt_batch) != 0) {
                if (g_cancel_active_inference.load(std::memory_order_relaxed)) {
                    return cancelled_response();
                }
                last_error = "Failed to decode prompt";
                native_log_write_raw(
                    std::string("[CORE] ERR: Decode prompt failed at chunk starting ")
                    + std::to_string(offset)
                    + "\n"
                );
                clear_inference_state();
                return wrap_generation_errors_in_json
                    ? "{\"stage\":\"prompt_decode\",\"error\":\"Failed to decode prompt\"}"
                    : "";
            }
        }
        const auto prompt_end = std::chrono::steady_clock::now();
        if (stats) {
            stats->prompt_ms = elapsed_ms(prompt_start, prompt_end);
        }

        auto sparams = llama_sampler_chain_default_params();
        struct llama_sampler* smpl = llama_sampler_chain_init(sparams);
        if (constrain_json) {
            struct llama_sampler* grammar = llama_sampler_init_grammar(
                vocab,
                note_json_grammar(),
                "root"
            );
            if (grammar != nullptr) {
                llama_sampler_chain_add(smpl, grammar);
            } else {
                ai_core_warn("run_inference failed to initialize note JSON grammar");
            }
        }
        llama_sampler_chain_add(smpl, llama_sampler_init_top_k(constrain_json ? 10 : 40));
        llama_sampler_chain_add(smpl, llama_sampler_init_top_p(constrain_json ? 0.80f : 0.90f, 1));
        llama_sampler_chain_add(smpl, llama_sampler_init_temp(temperature));
        llama_sampler_chain_add(smpl, llama_sampler_init_dist(1234));

        if (constrain_json && !response_prefix.empty()) {
            std::vector<llama_token> prefix_tokens(response_prefix.size() + 2);
            int prefix_count = llama_tokenize(
                vocab,
                response_prefix.c_str(),
                response_prefix.size(),
                prefix_tokens.data(),
                prefix_tokens.size(),
                false,
                true
            );
            if (prefix_count > 0) {
                prefix_tokens.resize(prefix_count);
                for (llama_token token : prefix_tokens) {
                    llama_sampler_accept(smpl, token);
                }
            }
        }

        std::string response = response_prefix;
        llama_token curr_token = -1;
        int n_gen = 0;
        llama_batch batch = llama_batch_get_one(&curr_token, 1);
        bool first_token_recorded = false;

        native_log_write_raw("[CORE] Generating tokens\n");
        while (n_gen < max_gen) {
            if (g_cancel_active_inference.load(std::memory_order_relaxed)) {
                last_error = "Inference cancelled";
                ai_core_warn("run_inference cancelled before sampling");
                break;
            }
            curr_token = llama_sampler_sample(smpl, ctx, -1);

            if (llama_vocab_is_eog(vocab, curr_token)) {
                native_log_write_raw("[CORE] Generation reached EOG\n");
                break;
            }

            char buf[128];
            int n = llama_token_to_piece(vocab, curr_token, buf, sizeof(buf), 0, true);
            if (n > 0) {
                std::string piece(buf, n);
                response.append(piece);
                if (on_chunk) {
                    on_chunk(piece);
                }
                if (constrain_json && has_complete_json_object(response)) {
                    n_gen++;
                    break;
                }
            }

            batch = llama_batch_get_one(&curr_token, 1);

            if (llama_decode(ctx, batch) != 0) {
                last_error = "Decode generation failed";
                native_log_write_raw("[CORE] Generation decode failed\n");
                break;
            }
            n_gen++;
            if (stats && !first_token_recorded) {
                stats->first_token_ms = elapsed_ms(prompt_end, std::chrono::steady_clock::now());
                first_token_recorded = true;
            }
        }
        native_log_write_raw(
            std::string("[CORE] Done. Length: ")
            + std::to_string(response.length())
            + "\n"
        );

        llama_sampler_free(smpl);
        llama_memory_clear(llama_get_memory(ctx), false);
        llama_set_abort_callback(ctx, nullptr, nullptr);

        const auto total_end = std::chrono::steady_clock::now();
        if (stats) {
            stats->generated_tokens = n_gen;
            stats->total_ms = elapsed_ms(total_start, total_end);
            if (n_gen > 0) {
                const double decode_total_ms = static_cast<double>(elapsed_ms(prompt_end, total_end));
                stats->decode_ms_per_token = decode_total_ms / static_cast<double>(n_gen);
            }
        }

        if (last_error == "Inference cancelled") {
            return wrap_generation_errors_in_json
                ? "{\"stage\":\"cancelled\",\"error\":\"Inference cancelled\"}"
                : "";
        }

        if (response == response_prefix ||
            response.find_first_not_of(" \t\r\n") == std::string::npos) {
            last_error = "Model returned empty response";
            ai_core_warn(
                "run_inference empty_response " + current_model_diagnostic_summary() +
                " generated_tokens=" + std::to_string(n_gen) +
                " total_ms=" + std::to_string(stats ? stats->total_ms : elapsed_ms(total_start, total_end))
            );
            return wrap_generation_errors_in_json
                ? "{\"stage\":\"generation\",\"error\":\"Model returned empty response\"}"
                : "";
        }

        return response;
    }

    static int elapsed_ms(
        const std::chrono::steady_clock::time_point& start,
        const std::chrono::steady_clock::time_point& end
    ) {
        return static_cast<int>(
            std::chrono::duration_cast<std::chrono::milliseconds>(end - start).count()
        );
    }

    static double model_size_mb(const char* model_path) {
        if (!model_path) {
            return 0.0;
        }
        FILE* file = fopen(model_path, "rb");
        if (!file) {
            return 0.0;
        }
        fseek(file, 0, SEEK_END);
        const long size = ftell(file);
        fclose(file);
        if (size <= 0) {
            return 0.0;
        }
        return static_cast<double>(size) / (1024.0 * 1024.0);
    }

    static double bytes_to_mb(size_t bytes) {
        return static_cast<double>(bytes) / (1024.0 * 1024.0);
    }

    static std::string read_model_meta_string(
        const struct llama_model* loaded_model,
        const char* key
    ) {
        if (!loaded_model || !key) {
            return "";
        }

        char buffer[512];
        const int32_t written = llama_model_meta_val_str(
            loaded_model,
            key,
            buffer,
            sizeof(buffer)
        );
        if (written <= 0) {
            return "";
        }

        const size_t size = static_cast<size_t>(
            std::min<int32_t>(written, static_cast<int32_t>(sizeof(buffer) - 1))
        );
        return std::string(buffer, size);
    }

    std::string current_model_diagnostic_summary() const {
        std::ostringstream buffer;
        buffer << "file="
               << (loaded_model_basename.empty() ? std::string("<unknown>") : loaded_model_basename)
               << " backend="
               << (loaded_backend_type.empty() ? std::string("<unknown>") : loaded_backend_type)
               << " profile="
               << (loaded_runtime_profile.empty() ? std::string("<unknown>") : loaded_runtime_profile)
               << " architecture="
               << (loaded_model_architecture.empty() ? std::string("<unknown>") : loaded_model_architecture)
               << " file_type_raw=" << loaded_model_file_type
               << " file_type="
               << (loaded_model_file_type_label.empty() ? std::string("unknown") : loaded_model_file_type_label)
               << " quantization_version=";
        if (loaded_model_quantization_version >= 0) {
            buffer << loaded_model_quantization_version;
        } else {
            buffer << "<unknown>";
        }
        buffer << " params=" << loaded_model_param_count
               << " size_mb=" << std::fixed << std::setprecision(2) << loaded_model_size_mb
               << " chat_template="
               << (loaded_model_has_chat_template ? "present" : "missing");
        return buffer.str();
    }

    std::string note_operation_mode_from_payload(const std::string& input_text) const {
        try {
            const json decoded = json::parse(input_text);
            if (!decoded.is_object()) {
                return "refine_only_note";
            }
            const auto found = decoded.find("operation_mode");
            if (found == decoded.end() || !found->is_string()) {
                return "refine_only_note";
            }
            return found->get<std::string>();
        } catch (...) {
            return "refine_only_note";
        }
    }

    int note_max_gen_for_operation(const std::string& operation_mode) const {
        if (operation_mode == "refine_only_note") {
            return 176;
        }
        if (operation_mode == "extract_actions") {
            return 192;
        }
        return 224;
    }

    std::string build_note_prompt(
        const std::string& input_text,
        const std::string& operation_mode
    ) const {
        const std::string& system_prompt_body =
            note_system_prompt_body_for_operation(operation_mode);
        if (uses_gemma4_turn_template()) {
            std::vector<ParsedChatMessage> messages = {
                {"system", system_prompt_body},
                {"user", input_text},
            };
            ai_core_info(
                "build_note_prompt rendered with native gemma4 turn renderer mode=" +
                operation_mode
            );
            return build_gemma4_turn_prompt(messages, true) + JSON_RESPONSE_PREFIX;
        }

        if (model) {
            const char* template_text = llama_model_chat_template(model, nullptr);
            if (template_text && template_text[0] != '\0') {
                const llama_chat_message messages[] = {
                    {"system", system_prompt_body.c_str()},
                    {"user", input_text.c_str()},
                };

                const size_t estimated_size = std::max<size_t>(
                    512,
                    (system_prompt_body.size() + input_text.size() + 32) * 2
                );
                std::vector<char> buffer(estimated_size);
                int32_t written = llama_chat_apply_template(
                    template_text,
                    messages,
                    2,
                    true,
                    buffer.data(),
                    static_cast<int32_t>(buffer.size())
                );

                if (written >= static_cast<int32_t>(buffer.size())) {
                    buffer.resize(static_cast<size_t>(written) + 1);
                    written = llama_chat_apply_template(
                        template_text,
                        messages,
                        2,
                        true,
                        buffer.data(),
                        static_cast<int32_t>(buffer.size())
                    );
                }

                if (written > 0 && written < static_cast<int32_t>(buffer.size())) {
                    std::string prompt(buffer.data(), static_cast<size_t>(written));
                    prompt += JSON_RESPONSE_PREFIX;
                    return prompt;
                }

                const std::string combined_user_prompt =
                    system_prompt_body +
                    "\n\nSource note:\n" +
                    input_text +
                    "\n\nReturn only the JSON object.";
                const llama_chat_message user_only_messages[] = {
                    {"user", combined_user_prompt.c_str()},
                };
                const size_t user_only_estimated_size = std::max<size_t>(
                    512,
                    (combined_user_prompt.size() + 32) * 2
                );
                std::vector<char> user_only_buffer(user_only_estimated_size);
                int32_t user_only_written = llama_chat_apply_template(
                    template_text,
                    user_only_messages,
                    1,
                    true,
                    user_only_buffer.data(),
                    static_cast<int32_t>(user_only_buffer.size())
                );

                if (user_only_written >= static_cast<int32_t>(user_only_buffer.size())) {
                    user_only_buffer.resize(static_cast<size_t>(user_only_written) + 1);
                    user_only_written = llama_chat_apply_template(
                        template_text,
                        user_only_messages,
                        1,
                        true,
                        user_only_buffer.data(),
                        static_cast<int32_t>(user_only_buffer.size())
                    );
                }

                if (user_only_written > 0 &&
                    user_only_written < static_cast<int32_t>(user_only_buffer.size())) {
                    std::string prompt(user_only_buffer.data(), static_cast<size_t>(user_only_written));
                    prompt += JSON_RESPONSE_PREFIX;
                    ai_core_warn(
                        "build_note_prompt rendered with user-only chat template fallback for architecture=" +
                        (loaded_model_architecture.empty() ? std::string("<unknown>") : loaded_model_architecture) +
                        " mode=" + operation_mode
                    );
                    return prompt;
                }

                ai_core_warn(
                    "build_note_prompt chat template rendering failed for architecture=" +
                    (loaded_model_architecture.empty() ? std::string("<unknown>") : loaded_model_architecture) +
                    ", using legacy wrapper mode=" + operation_mode
                );
            }
        }

        return std::string("System:\n") +
            system_prompt_body +
            "\nUser JSON:\n" +
            input_text +
            PROMPT_SUFFIX +
            JSON_RESPONSE_PREFIX;
    }

    std::string build_chat_prompt(const std::string& input_text) const {
        ParsedChatPayload structured_payload;
        const bool has_structured_payload = parse_chat_payload(input_text, structured_payload);

        if (uses_gemma4_turn_template()) {
            std::vector<ParsedChatMessage> messages;
            if (has_structured_payload) {
                if (!structured_payload.system_prompt.empty()) {
                    messages.push_back({"system", structured_payload.system_prompt});
                }
                messages.insert(
                    messages.end(),
                    structured_payload.conversation.begin(),
                    structured_payload.conversation.end()
                );
            } else {
                messages.push_back({"user", input_text});
            }

            ai_core_info("build_chat_prompt rendered with native gemma4 turn renderer");
            return build_gemma4_turn_prompt(messages, true);
        }

        if (model) {
            const char* template_text = llama_model_chat_template(model, nullptr);
            if (template_text && template_text[0] != '\0') {
                std::vector<std::string> roles;
                std::vector<std::string> contents;
                if (has_structured_payload) {
                    if (!structured_payload.system_prompt.empty()) {
                        roles.push_back("system");
                        contents.push_back(structured_payload.system_prompt);
                    }
                    for (const auto& message : structured_payload.conversation) {
                        roles.push_back(message.role);
                        contents.push_back(message.content);
                    }
                } else {
                    roles.push_back("user");
                    contents.push_back(input_text);
                }

                std::vector<llama_chat_message> messages;
                messages.reserve(roles.size());
                for (size_t i = 0; i < roles.size(); ++i) {
                    messages.push_back({roles[i].c_str(), contents[i].c_str()});
                }

                const size_t estimated_size =
                    std::max<size_t>(256, (input_text.size() + 32) * 2);
                std::vector<char> buffer(estimated_size);
                int32_t written = llama_chat_apply_template(
                    template_text,
                    messages.data(),
                    static_cast<int32_t>(messages.size()),
                    true,
                    buffer.data(),
                    static_cast<int32_t>(buffer.size())
                );

                if (written >= static_cast<int32_t>(buffer.size())) {
                    buffer.resize(static_cast<size_t>(written) + 1);
                    written = llama_chat_apply_template(
                        template_text,
                        messages.data(),
                        static_cast<int32_t>(messages.size()),
                        true,
                        buffer.data(),
                        static_cast<int32_t>(buffer.size())
                    );
                }

                if (written > 0 && written < static_cast<int32_t>(buffer.size())) {
                    return std::string(buffer.data(), static_cast<size_t>(written));
                }

                ai_core_warn(
                    "build_chat_prompt chat template rendering failed for architecture=" +
                    (loaded_model_architecture.empty() ? std::string("<unknown>") : loaded_model_architecture) +
                    ", using structured fallback"
                );
            }
        }

        if (has_structured_payload) {
            return flatten_chat_payload(structured_payload);
        }
        return input_text;
    }

    bool uses_gemma4_turn_template() const {
        return loaded_model_architecture == "gemma4";
    }

    std::string build_gemma4_turn_prompt(
        const std::vector<ParsedChatMessage>& messages,
        bool add_generation_prompt
    ) const {
        std::ostringstream buffer;
        for (const auto& message : messages) {
            append_gemma4_turn(buffer, message.role, message.content);
        }
        if (add_generation_prompt) {
            buffer << "<|turn>model\n";
        }
        return buffer.str();
    }

    void append_gemma4_turn(
        std::ostringstream& buffer,
        const std::string& raw_role,
        const std::string& raw_content
    ) const {
        const std::string content = trim_copy(raw_content);
        if (content.empty()) {
            return;
        }

        std::string role = raw_role;
        if (role == "assistant") {
            role = "model";
        } else if (role == "developer") {
            role = "system";
        } else if (role != "system" && role != "user" && role != "model") {
            role = "user";
        }

        buffer << "<|turn>" << role << "\n";
        buffer << content;
        buffer << "<turn|>\n";
    }

    static std::string escape_json(const std::string& input) {
        std::string output;
        output.reserve(input.size() + 8);
        for (const char ch : input) {
            switch (ch) {
                case '\\':
                    output += "\\\\";
                    break;
                case '"':
                    output += "\\\"";
                    break;
                case '\n':
                    output += "\\n";
                    break;
                case '\r':
                    output += "\\r";
                    break;
                case '\t':
                    output += "\\t";
                    break;
                default:
                    output += ch;
                    break;
            }
        }
        return output;
    }

    struct llama_model* model;
    struct llama_context* ctx;
    std::string last_error;
    std::string loaded_backend_type;
    std::string loaded_runtime_profile;
    std::string loaded_model_path;
    std::string loaded_model_basename;
    std::string loaded_model_architecture;
    int64_t loaded_model_file_type = -1;
    std::string loaded_model_file_type_label;
    int64_t loaded_model_quantization_version = -1;
    uint64_t loaded_model_param_count = 0;
    bool loaded_model_has_chat_template = false;
    double loaded_model_size_mb;
    VulkanSafetyMode loaded_vulkan_safety_mode;
};

LlamaAdapter* create_llama_adapter() {
    return new LlamaAdapter();
}

void destroy_llama_adapter(LlamaAdapter* adapter) {
    delete adapter;
}

bool llama_adapter_load_model(
    LlamaAdapter* adapter,
    const char* model_path,
    const char* backend_type,
    const char* runtime_profile
) {
    return adapter != nullptr &&
           adapter->load_model(model_path, backend_type, runtime_profile);
}

bool llama_adapter_set_runtime_profile(
    LlamaAdapter* adapter,
    const char* runtime_profile
) {
    return adapter != nullptr &&
           adapter->set_runtime_profile(runtime_profile);
}

void llama_adapter_unload_model(LlamaAdapter* adapter) {
    if (adapter != nullptr) {
        adapter->unload_model();
    }
}

std::string llama_adapter_infer_note(
    LlamaAdapter* adapter,
    const std::string& input_text
) {
    return adapter == nullptr
        ? std::string("{\"error\": \"Engine not initialized\"}")
        : adapter->infer_note(input_text);
}

std::string llama_adapter_infer_chat(
    LlamaAdapter* adapter,
    const std::string& prompt_text
) {
    return adapter == nullptr
        ? std::string("{\"error\": \"Engine not initialized\"}")
        : adapter->infer_chat(prompt_text);
}

std::string llama_adapter_infer_chat_stream(
    LlamaAdapter* adapter,
    const std::string& prompt_text,
    const std::function<void(const std::string&)>& on_chunk
) {
    return adapter == nullptr
        ? std::string("{\"error\": \"Engine not initialized\"}")
        : adapter->infer_chat_stream(prompt_text, on_chunk);
}

std::string llama_adapter_probe_backend(
    LlamaAdapter* adapter,
    const char* model_path,
    const char* backend_type
) {
    return adapter == nullptr
        ? std::string("{\"available\":false,\"compatible\":false,\"reason\":\"Engine not initialized\"}")
        : adapter->probe_backend(model_path, backend_type);
}

std::string llama_adapter_benchmark_backend(
    LlamaAdapter* adapter,
    const char* prompt_text,
    const char* operation_mode,
    int max_gen_tokens
) {
    return adapter == nullptr
        ? std::string("{\"success\":false,\"error\":\"Engine not initialized\"}")
        : adapter->benchmark_backend(prompt_text, operation_mode, max_gen_tokens);
}

const char* llama_adapter_last_error(LlamaAdapter* adapter) {
    return adapter == nullptr ? nullptr : adapter->last_error_c_str();
}

void llama_adapter_request_global_cancel() {
    LlamaAdapter::request_global_cancel();
}

} // namespace ai_core
