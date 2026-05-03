#pragma once

#include <functional>
#include <string>

namespace ai_core {

class LlamaAdapter;

LlamaAdapter* create_llama_adapter();
void destroy_llama_adapter(LlamaAdapter* adapter);

bool llama_adapter_load_model(
    LlamaAdapter* adapter,
    const char* model_path,
    const char* backend_type,
    const char* runtime_profile = "standard"
);

bool llama_adapter_set_runtime_profile(
    LlamaAdapter* adapter,
    const char* runtime_profile
);

void llama_adapter_unload_model(LlamaAdapter* adapter);

std::string llama_adapter_infer_note(
    LlamaAdapter* adapter,
    const std::string& input_text
);

std::string llama_adapter_infer_chat(
    LlamaAdapter* adapter,
    const std::string& prompt_text
);

std::string llama_adapter_infer_chat_stream(
    LlamaAdapter* adapter,
    const std::string& prompt_text,
    const std::function<void(const std::string&)>& on_chunk
);

std::string llama_adapter_probe_backend(
    LlamaAdapter* adapter,
    const char* model_path,
    const char* backend_type
);

std::string llama_adapter_benchmark_backend(
    LlamaAdapter* adapter,
    const char* prompt_text,
    const char* operation_mode,
    int max_gen_tokens
);

const char* llama_adapter_last_error(LlamaAdapter* adapter);
void llama_adapter_request_global_cancel();

}  // namespace ai_core
