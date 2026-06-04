#pragma once

#include <functional>
#include <string>
#include <vector>

#include "litert_lm_adapter.h"

namespace ai_core {

class LlamaAdapter;

class MindFlowAiEngine {
public:
    MindFlowAiEngine();
    ~MindFlowAiEngine();

    bool load_model(
        const char* model_path,
        const char* backend_type,
        const char* runtime_profile = "standard"
    );

    bool set_runtime_profile(const char* runtime_profile);
    void unload_model();

    std::string infer_note(const std::string& input_text);
    std::string infer_note_with_images(
        const std::string& input_text,
        const std::vector<LiteRtLmImageInput>& images
    );
    std::string infer_chat(const std::string& prompt_text);
    std::string infer_chat_with_images(
        const std::string& prompt_text,
        const std::vector<LiteRtLmImageInput>& images
    );
    std::string infer_chat_stream(
        const std::string& prompt_text,
        const std::function<void(const std::string&)>& on_chunk
    );
    std::string infer_chat_stream_with_images(
        const std::string& prompt_text,
        const std::vector<LiteRtLmImageInput>& images,
        const std::function<void(const std::string&)>& on_chunk
    );

    std::string probe_backend(
        const char* model_path,
        const char* backend_type
    );

    std::string benchmark_backend(
        const char* model_path,
        const char* backend_type,
        const char* runtime_profile,
        const char* prompt_text,
        const char* operation_mode,
        int max_gen_tokens
    );

    const char* last_error_c_str() const;
    void cancel_active_inference();

private:
    enum class ActiveRuntime {
        none,
        llama,
        litert_lm,
    };

    LlamaAdapter* llama_;
    LiteRtLmAdapter* litert_lm_;
    ActiveRuntime active_runtime_;
    mutable std::string last_error_;
};

MindFlowAiEngine* create_mindflow_ai_engine();
void destroy_mindflow_ai_engine(MindFlowAiEngine* engine);
void mindflow_ai_engine_request_global_cancel();

}  // namespace ai_core
