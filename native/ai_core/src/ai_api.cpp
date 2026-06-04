#include <string>
#include <cstring>
#include <cstdlib>
#include <cstdio>
#include <mutex>
#include <utility>
#include <vector>
#include <sys/stat.h>
#include <fcntl.h>
#include "../include/ai_api.h"
#include "llama.h"
#include "engine/litert_lm_adapter.h"
#include "engine/mindflow_ai_engine.h"

namespace ai_core {
bool configure_native_log_file(const char* log_file_path);
void native_log_write_raw(const std::string& message);
}

#ifdef __ANDROID__
#include <android/log.h>

static void llama_log_callback(enum ggml_log_level level, const char * text, void * user_data) {
    GGML_UNUSED(user_data);
    const char* safe_text = text != nullptr ? text : "";
    if (level == GGML_LOG_LEVEL_ERROR) {
        __android_log_print(ANDROID_LOG_ERROR, "AiCore", "%s", safe_text);
    } else if (level == GGML_LOG_LEVEL_WARN) {
        __android_log_print(ANDROID_LOG_WARN, "AiCore", "%s", safe_text);
    } else {
        __android_log_print(ANDROID_LOG_INFO, "AiCore", "%s", safe_text);
    }
    ai_core::native_log_write_raw(safe_text);
}
#endif

namespace ai_core {

namespace {

std::mutex g_native_log_mutex;
FILE* g_native_log_file = nullptr;
std::string g_native_log_path;

bool native_log_path_exists(const char* log_file_path) {
    if (!log_file_path || log_file_path[0] == '\0') {
        return false;
    }
    struct stat info {};
    return stat(log_file_path, &info) == 0;
}

std::string escape_json_text(const std::string& input) {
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

std::vector<LiteRtLmImageInput> copy_image_inputs(
    const ai_image_input_t* images,
    size_t image_count
) {
    std::vector<LiteRtLmImageInput> copied;
    if (images == nullptr || image_count == 0) {
        return copied;
    }
    copied.reserve(image_count);
    for (size_t index = 0; index < image_count; ++index) {
        const auto& image = images[index];
        LiteRtLmImageInput copied_image;
        if (image.path != nullptr && image.path[0] != '\0') {
            copied_image.path = image.path;
        }
        if (image.bytes != nullptr && image.byte_count > 0) {
            copied_image.bytes.assign(
                reinterpret_cast<const char*>(image.bytes),
                image.byte_count
            );
        }
        if (copied_image.path.empty() && copied_image.bytes.empty()) {
            continue;
        }
        copied.push_back(std::move(copied_image));
    }
    return copied;
}

}  // namespace

bool configure_native_log_file(const char* log_file_path) {
    if (!log_file_path || log_file_path[0] == '\0') {
        return false;
    }

    std::lock_guard<std::mutex> lock(g_native_log_mutex);
    const bool same_path = g_native_log_path == log_file_path;
    const bool file_ready =
        g_native_log_file != nullptr && native_log_path_exists(log_file_path);
    if (same_path && file_ready) {
        return false;
    }

    FILE* next_file = fopen(log_file_path, "a");
    if (next_file == nullptr) {
#ifdef __ANDROID__
        __android_log_print(
            ANDROID_LOG_WARN,
            "AiCore",
            "Native logging file open failed. path=%s",
            log_file_path
        );
#endif
        return false;
    }

    setvbuf(next_file, NULL, _IONBF, 0);
    if (g_native_log_file != nullptr) {
        fclose(g_native_log_file);
    }
    g_native_log_file = next_file;
    g_native_log_path = log_file_path;
    return true;
}

void native_log_write_raw(const std::string& message) {
    if (message.empty()) {
        return;
    }

    std::lock_guard<std::mutex> lock(g_native_log_mutex);
    if (g_native_log_file == nullptr) {
        return;
    }

    fwrite(message.data(), 1, message.size(), g_native_log_file);
    fflush(g_native_log_file);
}

}  // namespace ai_core

using namespace ai_core;

#ifndef MINDFLOW_NATIVE_BUILD_STAMP
#define MINDFLOW_NATIVE_BUILD_STAMP "local-dev-native"
#endif

#ifndef MINDFLOW_RUNTIME_COMPATIBILITY_VERSION
#define MINDFLOW_RUNTIME_COMPATIBILITY_VERSION "phase8-gemma-v4"
#endif

#ifndef MINDFLOW_VENDORED_LITERT_LM_TAG
#define MINDFLOW_VENDORED_LITERT_LM_TAG "unknown"
#endif

extern "C" {

AI_API const char* ai_runtime_info(void) {
#if defined(MINDFLOW_ANDROID_VULKAN_BF16_SHADERS_ENABLED) && MINDFLOW_ANDROID_VULKAN_BF16_SHADERS_ENABLED
    static constexpr const char* k_android_vulkan_bf16_shaders_enabled = "true";
#else
    static constexpr const char* k_android_vulkan_bf16_shaders_enabled = "false";
#endif
    std::string litert_unavailable_reason;
    const bool supports_litert_lm_runtime =
        litert_lm_runtime_available(&litert_unavailable_reason);
    const bool supports_multimodal_symbols = supports_litert_lm_runtime;
    static std::string payload;
    payload =
        std::string("{")
        + "\"nativeBuildStamp\":\"" MINDFLOW_NATIVE_BUILD_STAMP "\","
        + "\"runtimeCompatibilityVersion\":\"" MINDFLOW_RUNTIME_COMPATIBILITY_VERSION "\","
        + "\"vendoredLiteRtLmTag\":\"" MINDFLOW_VENDORED_LITERT_LM_TAG "\","
        + "\"compiledDate\":\"" + __DATE__ + "\","
        + "\"compiledTime\":\"" + __TIME__ + "\","
        + "\"nativeAbiVersion\":2,"
        + "\"gemma4TurnRenderer\":true,"
        + "\"gemma4GenerationPrompt\":\"model_turn_only\","
        + "\"gemma4AddsThoughtChannel\":false,"
        + "\"androidVulkanBf16ShadersEnabled\":" + k_android_vulkan_bf16_shaders_enabled + ","
        + "\"supportsLiteRtLmRuntime\":" + (supports_litert_lm_runtime ? "true" : "false") + ","
        + "\"supportsMultimodalSymbols\":" + (supports_multimodal_symbols ? "true" : "false") + ","
        + "\"visionProbePassed\":false,"
        + "\"liteRtLmRuntimeUnavailableReason\":\"" + escape_json_text(litert_unavailable_reason) + "\","
        + "\"supportsBackendProfile\":true,"
        + "\"supportsImageChat\":false,"
        + "\"supportsImageNoteRefine\":false,"
        + "\"supportsStreamingChat\":true,"
        + "\"supportsBackendProbe\":true,"
        + "\"supportsBackendBenchmark\":true,"
        + "\"supportsCancel\":true"
        + "}";
    return payload.c_str();
}

AI_API int ai_init(ai_handle_t* out_handle) {
#ifdef __ANDROID__
    llama_log_set(llama_log_callback, nullptr);
#endif
    *out_handle = create_mindflow_ai_engine();
    return 0;
}

AI_API int ai_shutdown(ai_handle_t handle) {
    if (handle) {
        destroy_mindflow_ai_engine(static_cast<MindFlowAiEngine*>(handle));
    }
    return 0;
}

AI_API int ai_load_model(ai_handle_t handle, const char* model_path) {
    if (!handle) return -1;
    auto engine = static_cast<MindFlowAiEngine*>(handle);
    return engine->load_model(model_path, "llama_cpu") ? 0 : -2;
}

AI_API int ai_load_model_with_backend(
    ai_handle_t handle,
    const char* model_path,
    const char* backend_type
) {
    if (!handle || !model_path || !backend_type) return -1;
    auto engine = static_cast<MindFlowAiEngine*>(handle);
    return engine->load_model(model_path, backend_type, "standard")
        ? 0
        : -2;
}

AI_API int ai_load_model_with_backend_profile(
    ai_handle_t handle,
    const char* model_path,
    const char* backend_type,
    const char* runtime_profile
) {
    if (!handle || !model_path || !backend_type || !runtime_profile) return -1;
    auto engine = static_cast<MindFlowAiEngine*>(handle);
    return engine->load_model(model_path, backend_type, runtime_profile)
        ? 0
        : -2;
}

AI_API int ai_set_runtime_profile(
    ai_handle_t handle,
    const char* runtime_profile
) {
    if (!handle || !runtime_profile) return -1;
    auto engine = static_cast<MindFlowAiEngine*>(handle);
    return engine->set_runtime_profile(runtime_profile) ? 0 : -2;
}

AI_API int ai_unload_model(ai_handle_t handle) {
    if (!handle) return -1;
    auto engine = static_cast<MindFlowAiEngine*>(handle);
    engine->unload_model();
    return 0;
}

AI_API int ai_process_note(
    ai_handle_t handle,
    const char* input_text,
    char** output_json
) {
    if (!handle || !input_text) return -1;
    auto engine = static_cast<MindFlowAiEngine*>(handle);
    std::string result = engine->infer_note(input_text);
    *output_json = strdup(result.c_str());
    return 0;
}

AI_API int ai_process_note_with_images(
    ai_handle_t handle,
    const char* input_text,
    const ai_image_input_t* images,
    size_t image_count,
    char** output_json
) {
    if (!handle || !input_text || !output_json) return -1;
    auto engine = static_cast<MindFlowAiEngine*>(handle);
    std::vector<LiteRtLmImageInput> image_inputs =
        copy_image_inputs(images, image_count);
    std::string result = engine->infer_note_with_images(input_text, image_inputs);
    *output_json = strdup(result.c_str());
    return 0;
}

AI_API int ai_process_chat(
    ai_handle_t handle,
    const char* prompt_text,
    char** output_text
) {
    if (!handle || !prompt_text) return -1;
    auto engine = static_cast<MindFlowAiEngine*>(handle);
    std::string result = engine->infer_chat(prompt_text);
    *output_text = strdup(result.c_str());
    return 0;
}

AI_API int ai_process_chat_with_images(
    ai_handle_t handle,
    const char* prompt_text,
    const ai_image_input_t* images,
    size_t image_count,
    char** output_text
) {
    if (!handle || !prompt_text || !output_text) return -1;
    auto engine = static_cast<MindFlowAiEngine*>(handle);
    std::vector<LiteRtLmImageInput> image_inputs =
        copy_image_inputs(images, image_count);
    std::string result = engine->infer_chat_with_images(prompt_text, image_inputs);
    *output_text = strdup(result.c_str());
    return 0;
}

AI_API int ai_process_chat_stream(
    ai_handle_t handle,
    const char* prompt_text,
    ai_stream_callback_t callback,
    void* user_data,
    char** output_text
) {
    if (!handle || !prompt_text || !output_text) return -1;
    auto engine = static_cast<MindFlowAiEngine*>(handle);
    std::string result = engine->infer_chat_stream(
        prompt_text,
        [callback, user_data](const std::string& piece) {
            if (callback) {
                callback(piece.c_str(), user_data);
            }
        }
    );
    *output_text = strdup(result.c_str());
    return 0;
}

AI_API int ai_process_chat_stream_with_images(
    ai_handle_t handle,
    const char* prompt_text,
    const ai_image_input_t* images,
    size_t image_count,
    ai_stream_callback_t callback,
    void* user_data,
    char** output_text
) {
    if (!handle || !prompt_text || !output_text) return -1;
    auto engine = static_cast<MindFlowAiEngine*>(handle);
    std::vector<LiteRtLmImageInput> image_inputs =
        copy_image_inputs(images, image_count);
    std::string result = engine->infer_chat_stream_with_images(
        prompt_text,
        image_inputs,
        [callback, user_data](const std::string& piece) {
            if (callback) {
                callback(piece.c_str(), user_data);
            }
        }
    );
    *output_text = strdup(result.c_str());
    return 0;
}

AI_API int ai_probe_backend(
    ai_handle_t handle,
    const char* model_path,
    const char* backend_type,
    char** output_json
) {
    if (!handle || !model_path || !backend_type || !output_json) return -1;
    auto engine = static_cast<MindFlowAiEngine*>(handle);
    std::string result = engine->probe_backend(model_path, backend_type);
    *output_json = strdup(result.c_str());
    return 0;
}

AI_API int ai_benchmark_backend(
    ai_handle_t handle,
    const char* model_path,
    const char* backend_type,
    const char* runtime_profile,
    const char* prompt_text,
    const char* operation_mode,
    int max_gen_tokens,
    char** output_json
) {
    if (!handle || !model_path || !backend_type || !runtime_profile ||
        !prompt_text || !operation_mode || !output_json) {
        return -1;
    }
    auto engine = static_cast<MindFlowAiEngine*>(handle);
    std::string result = engine->benchmark_backend(
        model_path,
        backend_type,
        runtime_profile,
        prompt_text,
        operation_mode,
        max_gen_tokens
    );
    *output_json = strdup(result.c_str());
    return 0;
}

AI_API int ai_cancel_active_inference(void) {
    mindflow_ai_engine_request_global_cancel();
    return 0;
}

AI_API const char* ai_last_error(ai_handle_t handle) {
    if (!handle) return nullptr;
    auto engine = static_cast<MindFlowAiEngine*>(handle);
    return engine->last_error_c_str();
}

AI_API void ai_free_string(char* str) {
    if (str) free(str);
}

AI_API void ai_setup_logging(const char* log_file_path) {
    if (!log_file_path || log_file_path[0] == '\0') {
        return;
    }

    if (!ai_core::configure_native_log_file(log_file_path)) {
        return;
    }

    const std::string banner =
#ifdef __ANDROID__
        std::string("\n--- AI Native Logging Initialized (Android) path=") + log_file_path + " ---\n";
#else
        std::string("\n--- AI Native Logging Initialized path=") + log_file_path + " ---\n";
#endif

#ifdef __ANDROID__
    __android_log_print(
        ANDROID_LOG_INFO,
        "AiCore",
        "Native Logging Initialized via Logcat. path=%s",
        log_file_path
    );
#endif
    ai_core::native_log_write_raw(banner);
}

}
