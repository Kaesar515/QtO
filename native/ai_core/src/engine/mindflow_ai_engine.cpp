#include "mindflow_ai_engine.h"

#include <mutex>

#include "litert_lm_adapter.h"
#include "llama_adapter.h"

namespace ai_core {

namespace {

constexpr const char* kLiteRtLmBackendType = "android_litert_lm";

std::mutex g_active_engine_mutex;
MindFlowAiEngine* g_active_engine = nullptr;

std::string escape_json(const std::string& input) {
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

bool is_litert_lm_backend(const char* backend_type) {
    return backend_type != nullptr &&
           std::string(backend_type) == kLiteRtLmBackendType;
}

}  // namespace

MindFlowAiEngine::MindFlowAiEngine()
    : llama_(create_llama_adapter()),
      litert_lm_(create_litert_lm_adapter()),
      active_runtime_(ActiveRuntime::none) {}

MindFlowAiEngine::~MindFlowAiEngine() {
    destroy_llama_adapter(llama_);
    llama_ = nullptr;
    destroy_litert_lm_adapter(litert_lm_);
    litert_lm_ = nullptr;
    active_runtime_ = ActiveRuntime::none;
}

bool MindFlowAiEngine::load_model(
    const char* model_path,
    const char* backend_type,
    const char* runtime_profile
) {
    if (is_litert_lm_backend(backend_type)) {
        if (litert_lm_ == nullptr) {
            last_error_ = "LiteRT-LM runtime is not initialized.";
            return false;
        }
        if (litert_lm_adapter_load_model(
                litert_lm_,
                model_path,
                backend_type,
                runtime_profile
            )) {
            if (llama_ != nullptr) {
                llama_adapter_unload_model(llama_);
            }
            active_runtime_ = ActiveRuntime::litert_lm;
            last_error_.clear();
            return true;
        }
        const char* error = litert_lm_adapter_last_error(litert_lm_);
        last_error_ = error != nullptr ? error : "Failed to load LiteRT-LM model.";
        return false;
    }

    if (llama_ == nullptr) {
        last_error_ = "Llama runtime is not initialized.";
        return false;
    }
    if (llama_adapter_load_model(llama_, model_path, backend_type, runtime_profile)) {
        if (litert_lm_ != nullptr) {
            litert_lm_adapter_unload_model(litert_lm_);
        }
        active_runtime_ = ActiveRuntime::llama;
        last_error_.clear();
        return true;
    }
    const char* error = llama_adapter_last_error(llama_);
    last_error_ = error != nullptr ? error : "Failed to load model.";
    return false;
}

bool MindFlowAiEngine::set_runtime_profile(const char* runtime_profile) {
    switch (active_runtime_) {
        case ActiveRuntime::llama:
            if (llama_ == nullptr) {
                last_error_ = "Llama runtime is not initialized.";
                return false;
            }
            if (llama_adapter_set_runtime_profile(llama_, runtime_profile)) {
                last_error_.clear();
                return true;
            }
            {
                const char* error = llama_adapter_last_error(llama_);
                last_error_ = error != nullptr ? error : "Failed to set runtime profile.";
                return false;
            }
        case ActiveRuntime::litert_lm:
            if (litert_lm_ == nullptr) {
                last_error_ = "LiteRT-LM runtime is not initialized.";
                return false;
            }
            if (litert_lm_adapter_set_runtime_profile(litert_lm_, runtime_profile)) {
                last_error_.clear();
                return true;
            }
            {
                const char* error = litert_lm_adapter_last_error(litert_lm_);
                last_error_ = error != nullptr ? error : "Failed to set LiteRT-LM runtime profile.";
                return false;
            }
        case ActiveRuntime::none:
            last_error_ = "Engine not initialized.";
            return false;
    }
    last_error_ = "Engine not initialized.";
    return false;
}

void MindFlowAiEngine::unload_model() {
    if (llama_ != nullptr) {
        llama_adapter_unload_model(llama_);
    }
    if (litert_lm_ != nullptr) {
        litert_lm_adapter_unload_model(litert_lm_);
    }
    active_runtime_ = ActiveRuntime::none;
    last_error_.clear();
}

std::string MindFlowAiEngine::infer_note(const std::string& input_text) {
    switch (active_runtime_) {
        case ActiveRuntime::llama: {
            if (llama_ == nullptr) {
                last_error_ = "Llama runtime is not initialized.";
                return "{\"error\": \"Engine not initialized\"}";
            }
            const std::string result = llama_adapter_infer_note(llama_, input_text);
            const char* error = llama_adapter_last_error(llama_);
            last_error_ = error != nullptr ? error : "";
            return result;
        }
        case ActiveRuntime::litert_lm: {
            if (litert_lm_ == nullptr) {
                last_error_ = "LiteRT-LM runtime is not initialized.";
                return "{\"error\": \"Engine not initialized\"}";
            }
            const std::string result = litert_lm_adapter_infer_note(litert_lm_, input_text);
            const char* error = litert_lm_adapter_last_error(litert_lm_);
            last_error_ = error != nullptr ? error : "";
            return result;
        }
        case ActiveRuntime::none:
            last_error_ = "Engine not initialized.";
            return "{\"error\": \"Engine not initialized\"}";
    }
    last_error_ = "Engine not initialized.";
    return "{\"error\": \"Engine not initialized\"}";
}

std::string MindFlowAiEngine::infer_note_with_images(
    const std::string& input_text,
    const std::vector<std::string>& image_bytes
) {
    switch (active_runtime_) {
        case ActiveRuntime::llama:
            last_error_ = "Image inputs are not supported by the active llama runtime.";
            return std::string("{\"error\":\"") +
                escape_json(last_error_) +
                "\"}";
        case ActiveRuntime::litert_lm: {
            if (litert_lm_ == nullptr) {
                last_error_ = "LiteRT-LM runtime is not initialized.";
                return "{\"error\": \"Engine not initialized\"}";
            }
            const std::string result = litert_lm_adapter_infer_note_with_images(
                litert_lm_,
                input_text,
                image_bytes
            );
            const char* error = litert_lm_adapter_last_error(litert_lm_);
            last_error_ = error != nullptr ? error : "";
            return result;
        }
        case ActiveRuntime::none:
            last_error_ = "Engine not initialized.";
            return "{\"error\": \"Engine not initialized\"}";
    }
    last_error_ = "Engine not initialized.";
    return "{\"error\": \"Engine not initialized\"}";
}

std::string MindFlowAiEngine::infer_chat(const std::string& prompt_text) {
    switch (active_runtime_) {
        case ActiveRuntime::llama: {
            if (llama_ == nullptr) {
                last_error_ = "Llama runtime is not initialized.";
                return "{\"error\": \"Engine not initialized\"}";
            }
            const std::string result = llama_adapter_infer_chat(llama_, prompt_text);
            const char* error = llama_adapter_last_error(llama_);
            last_error_ = error != nullptr ? error : "";
            return result;
        }
        case ActiveRuntime::litert_lm: {
            if (litert_lm_ == nullptr) {
                last_error_ = "LiteRT-LM runtime is not initialized.";
                return "{\"error\": \"Engine not initialized\"}";
            }
            const std::string result = litert_lm_adapter_infer_chat(litert_lm_, prompt_text);
            const char* error = litert_lm_adapter_last_error(litert_lm_);
            last_error_ = error != nullptr ? error : "";
            return result;
        }
        case ActiveRuntime::none:
            last_error_ = "Engine not initialized.";
            return "{\"error\": \"Engine not initialized\"}";
    }
    last_error_ = "Engine not initialized.";
    return "{\"error\": \"Engine not initialized\"}";
}

std::string MindFlowAiEngine::infer_chat_with_images(
    const std::string& prompt_text,
    const std::vector<std::string>& image_bytes
) {
    switch (active_runtime_) {
        case ActiveRuntime::llama:
            last_error_ = "Image inputs are not supported by the active llama runtime.";
            return std::string("{\"error\":\"") +
                escape_json(last_error_) +
                "\"}";
        case ActiveRuntime::litert_lm: {
            if (litert_lm_ == nullptr) {
                last_error_ = "LiteRT-LM runtime is not initialized.";
                return "{\"error\": \"Engine not initialized\"}";
            }
            const std::string result = litert_lm_adapter_infer_chat_with_images(
                litert_lm_,
                prompt_text,
                image_bytes
            );
            const char* error = litert_lm_adapter_last_error(litert_lm_);
            last_error_ = error != nullptr ? error : "";
            return result;
        }
        case ActiveRuntime::none:
            last_error_ = "Engine not initialized.";
            return "{\"error\": \"Engine not initialized\"}";
    }
    last_error_ = "Engine not initialized.";
    return "{\"error\": \"Engine not initialized\"}";
}

std::string MindFlowAiEngine::infer_chat_stream(
    const std::string& prompt_text,
    const std::function<void(const std::string&)>& on_chunk
) {
    switch (active_runtime_) {
        case ActiveRuntime::llama: {
            if (llama_ == nullptr) {
                last_error_ = "Llama runtime is not initialized.";
                return "{\"error\": \"Engine not initialized\"}";
            }
            const std::string result = llama_adapter_infer_chat_stream(
                llama_,
                prompt_text,
                on_chunk
            );
            const char* error = llama_adapter_last_error(llama_);
            last_error_ = error != nullptr ? error : "";
            return result;
        }
        case ActiveRuntime::litert_lm: {
            if (litert_lm_ == nullptr) {
                last_error_ = "LiteRT-LM runtime is not initialized.";
                return "{\"error\": \"Engine not initialized\"}";
            }
            const std::string result = litert_lm_adapter_infer_chat_stream(
                litert_lm_,
                prompt_text,
                on_chunk
            );
            const char* error = litert_lm_adapter_last_error(litert_lm_);
            last_error_ = error != nullptr ? error : "";
            return result;
        }
        case ActiveRuntime::none:
            last_error_ = "Engine not initialized.";
            return "{\"error\": \"Engine not initialized\"}";
    }
    last_error_ = "Engine not initialized.";
    return "{\"error\": \"Engine not initialized\"}";
}

std::string MindFlowAiEngine::infer_chat_stream_with_images(
    const std::string& prompt_text,
    const std::vector<std::string>& image_bytes,
    const std::function<void(const std::string&)>& on_chunk
) {
    switch (active_runtime_) {
        case ActiveRuntime::llama:
            last_error_ = "Image inputs are not supported by the active llama runtime.";
            return std::string("{\"error\":\"") +
                escape_json(last_error_) +
                "\"}";
        case ActiveRuntime::litert_lm: {
            if (litert_lm_ == nullptr) {
                last_error_ = "LiteRT-LM runtime is not initialized.";
                return "{\"error\": \"Engine not initialized\"}";
            }
            const std::string result =
                litert_lm_adapter_infer_chat_stream_with_images(
                    litert_lm_,
                    prompt_text,
                    image_bytes,
                    on_chunk
                );
            const char* error = litert_lm_adapter_last_error(litert_lm_);
            last_error_ = error != nullptr ? error : "";
            return result;
        }
        case ActiveRuntime::none:
            last_error_ = "Engine not initialized.";
            return "{\"error\": \"Engine not initialized\"}";
    }
    last_error_ = "Engine not initialized.";
    return "{\"error\": \"Engine not initialized\"}";
}

std::string MindFlowAiEngine::probe_backend(
    const char* model_path,
    const char* backend_type
) {
    if (is_litert_lm_backend(backend_type)) {
        if (litert_lm_ == nullptr) {
            last_error_ = "LiteRT-LM runtime is not initialized.";
            return "{\"available\":false,\"compatible\":false,\"reason\":\"Engine not initialized\"}";
        }
        const std::string result = litert_lm_adapter_probe_backend(
            litert_lm_,
            model_path,
            backend_type
        );
        const char* error = litert_lm_adapter_last_error(litert_lm_);
        last_error_ = error != nullptr ? error : "";
        return result;
    }

    if (llama_ == nullptr) {
        last_error_ = "Llama runtime is not initialized.";
        return "{\"available\":false,\"compatible\":false,\"reason\":\"Engine not initialized\"}";
    }
    const std::string result = llama_adapter_probe_backend(
        llama_,
        model_path,
        backend_type
    );
    const char* error = llama_adapter_last_error(llama_);
    last_error_ = error != nullptr ? error : "";
    return result;
}

std::string MindFlowAiEngine::benchmark_backend(
    const char* model_path,
    const char* backend_type,
    const char* runtime_profile,
    const char* prompt_text,
    const char* operation_mode,
    int max_gen_tokens
) {
    if (is_litert_lm_backend(backend_type)) {
        if (litert_lm_ == nullptr) {
            last_error_ = "LiteRT-LM runtime is not initialized.";
            return "{\"success\":false,\"error\":\"Engine not initialized\"}";
        }
        if (runtime_profile != nullptr && runtime_profile[0] != '\0' &&
            !litert_lm_adapter_set_runtime_profile(litert_lm_, runtime_profile)) {
            const char* error = litert_lm_adapter_last_error(litert_lm_);
            last_error_ = error != nullptr
                ? error
                : "Failed to set LiteRT-LM runtime profile for benchmark.";
            return std::string("{\"success\":false,\"error\":\"") +
                   escape_json(last_error_) +
                   "\"}";
        }
        const std::string result = litert_lm_adapter_benchmark_backend(
            litert_lm_,
            model_path,
            backend_type,
            prompt_text,
            operation_mode,
            max_gen_tokens
        );
        const char* error = litert_lm_adapter_last_error(litert_lm_);
        last_error_ = error != nullptr ? error : "";
        return result;
    }

    if (llama_ == nullptr) {
        last_error_ = "Llama runtime is not initialized.";
        return "{\"success\":false,\"error\":\"Engine not initialized\"}";
    }
    const char* effective_runtime_profile =
        (runtime_profile != nullptr && runtime_profile[0] != '\0')
        ? runtime_profile
        : "standard";
    if (!llama_adapter_load_model(
            llama_,
            model_path,
            backend_type,
            effective_runtime_profile)) {
        const char* error = llama_adapter_last_error(llama_);
        last_error_ = error != nullptr ? error : "Failed to load model for benchmark.";
        return std::string("{\"success\":false,\"error\":\"") +
               escape_json(last_error_) +
               "\"}";
    }
    const std::string result = llama_adapter_benchmark_backend(
        llama_,
        prompt_text,
        operation_mode,
        max_gen_tokens
    );
    if (litert_lm_ != nullptr) {
        litert_lm_adapter_unload_model(litert_lm_);
    }
    active_runtime_ = ActiveRuntime::llama;
    const char* error = llama_adapter_last_error(llama_);
    last_error_ = error != nullptr ? error : "";
    return result;
}

const char* MindFlowAiEngine::last_error_c_str() const {
    if (!last_error_.empty()) {
        return last_error_.c_str();
    }
    switch (active_runtime_) {
        case ActiveRuntime::llama:
            return llama_ == nullptr ? nullptr : llama_adapter_last_error(llama_);
        case ActiveRuntime::litert_lm:
            return litert_lm_ == nullptr ? nullptr : litert_lm_adapter_last_error(litert_lm_);
        case ActiveRuntime::none:
            return nullptr;
    }
    return nullptr;
}

void MindFlowAiEngine::cancel_active_inference() {
    switch (active_runtime_) {
        case ActiveRuntime::llama:
            llama_adapter_request_global_cancel();
            return;
        case ActiveRuntime::litert_lm:
            litert_lm_adapter_request_global_cancel();
            return;
        case ActiveRuntime::none:
            break;
    }
}

MindFlowAiEngine* create_mindflow_ai_engine() {
    auto* engine = new MindFlowAiEngine();
    {
        std::lock_guard<std::mutex> lock(g_active_engine_mutex);
        g_active_engine = engine;
    }
    return engine;
}

void destroy_mindflow_ai_engine(MindFlowAiEngine* engine) {
    {
        std::lock_guard<std::mutex> lock(g_active_engine_mutex);
        if (g_active_engine == engine) {
            g_active_engine = nullptr;
        }
    }
    delete engine;
}

void mindflow_ai_engine_request_global_cancel() {
    std::lock_guard<std::mutex> lock(g_active_engine_mutex);
    if (g_active_engine != nullptr) {
        g_active_engine->cancel_active_inference();
        return;
    }
    llama_adapter_request_global_cancel();
    litert_lm_adapter_request_global_cancel();
}

}  // namespace ai_core
