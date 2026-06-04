#pragma once

#include <functional>
#include <string>
#include <vector>

namespace ai_core {

class LiteRtLmAdapter;

bool litert_lm_runtime_available(std::string* unavailable_reason = nullptr);
const char* litert_lm_runtime_unavailable_reason();

struct LiteRtLmImageInput {
    std::string path;
    std::string bytes;
};

LiteRtLmAdapter* create_litert_lm_adapter();
void destroy_litert_lm_adapter(LiteRtLmAdapter* adapter);

bool litert_lm_adapter_load_model(
    LiteRtLmAdapter* adapter,
    const char* model_path,
    const char* backend_type,
    const char* runtime_profile = "standard"
);

bool litert_lm_adapter_set_runtime_profile(
    LiteRtLmAdapter* adapter,
    const char* runtime_profile
);

void litert_lm_adapter_unload_model(LiteRtLmAdapter* adapter);

std::string litert_lm_adapter_infer_note(
    LiteRtLmAdapter* adapter,
    const std::string& input_text
);
std::string litert_lm_adapter_infer_note_with_images(
    LiteRtLmAdapter* adapter,
    const std::string& input_text,
    const std::vector<LiteRtLmImageInput>& images
);

std::string litert_lm_adapter_infer_chat(
    LiteRtLmAdapter* adapter,
    const std::string& prompt_text
);
std::string litert_lm_adapter_infer_chat_with_images(
    LiteRtLmAdapter* adapter,
    const std::string& prompt_text,
    const std::vector<LiteRtLmImageInput>& images
);

std::string litert_lm_adapter_infer_chat_stream(
    LiteRtLmAdapter* adapter,
    const std::string& prompt_text,
    const std::function<void(const std::string&)>& on_chunk
);
std::string litert_lm_adapter_infer_chat_stream_with_images(
    LiteRtLmAdapter* adapter,
    const std::string& prompt_text,
    const std::vector<LiteRtLmImageInput>& images,
    const std::function<void(const std::string&)>& on_chunk
);

std::string litert_lm_adapter_probe_backend(
    LiteRtLmAdapter* adapter,
    const char* model_path,
    const char* backend_type
);

std::string litert_lm_adapter_benchmark_backend(
    LiteRtLmAdapter* adapter,
    const char* model_path,
    const char* backend_type,
    const char* prompt_text,
    const char* operation_mode,
    int max_gen_tokens
);

const char* litert_lm_adapter_last_error(LiteRtLmAdapter* adapter);
void litert_lm_adapter_request_global_cancel();

}  // namespace ai_core
