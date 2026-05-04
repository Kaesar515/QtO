#include "litert_lm_adapter.h"

namespace ai_core {

namespace {

constexpr const char* kLiteRtLmUnavailableReason =
    "LiteRT-LM is not packaged/implemented in this repo snapshot.";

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

std::string unavailable_error_json() {
    return std::string("{\"error\":\"") +
           escape_json(kLiteRtLmUnavailableReason) +
           "\"}";
}

}  // namespace

class LiteRtLmAdapter {
public:
    bool load_model(
        const char* model_path,
        const char* backend_type,
        const char* runtime_profile
    ) {
        (void)model_path;
        (void)backend_type;
        (void)runtime_profile;
        last_error_ = kLiteRtLmUnavailableReason;
        return false;
    }

    bool set_runtime_profile(const char* runtime_profile) {
        (void)runtime_profile;
        last_error_ = kLiteRtLmUnavailableReason;
        return false;
    }

    void unload_model() {
        last_error_.clear();
    }

    std::string infer_note(const std::string& input_text) {
        (void)input_text;
        last_error_ = kLiteRtLmUnavailableReason;
        return unavailable_error_json();
    }

    std::string infer_chat(const std::string& prompt_text) {
        (void)prompt_text;
        last_error_ = kLiteRtLmUnavailableReason;
        return unavailable_error_json();
    }

    std::string infer_chat_stream(
        const std::string& prompt_text,
        const std::function<void(const std::string&)>& on_chunk
    ) {
        (void)prompt_text;
        (void)on_chunk;
        last_error_ = kLiteRtLmUnavailableReason;
        return unavailable_error_json();
    }

    std::string probe_backend(const char* model_path, const char* backend_type) {
        (void)model_path;
        last_error_ = kLiteRtLmUnavailableReason;
        const std::string backend = backend_type != nullptr
            ? backend_type
            : "android_litert_lm";
        return std::string("{\"available\":false,\"compatible\":false,\"backend\":\"") +
               escape_json(backend) +
               "\",\"reason\":\"" +
               escape_json(last_error_) +
               "\"}";
    }

    std::string benchmark_backend(
        const char* model_path,
        const char* backend_type,
        const char* prompt_text,
        const char* operation_mode,
        int max_gen_tokens
    ) {
        (void)model_path;
        (void)backend_type;
        (void)prompt_text;
        (void)operation_mode;
        (void)max_gen_tokens;
        last_error_ = kLiteRtLmUnavailableReason;
        return std::string("{\"success\":false,\"error\":\"") +
               escape_json(last_error_) +
               "\"}";
    }

    const char* last_error_c_str() const {
        return last_error_.empty() ? nullptr : last_error_.c_str();
    }

    static void request_global_cancel() {}

private:
    std::string last_error_;
};

LiteRtLmAdapter* create_litert_lm_adapter() {
    return new LiteRtLmAdapter();
}

void destroy_litert_lm_adapter(LiteRtLmAdapter* adapter) {
    delete adapter;
}

bool litert_lm_adapter_load_model(
    LiteRtLmAdapter* adapter,
    const char* model_path,
    const char* backend_type,
    const char* runtime_profile
) {
    return adapter != nullptr &&
           adapter->load_model(model_path, backend_type, runtime_profile);
}

bool litert_lm_adapter_set_runtime_profile(
    LiteRtLmAdapter* adapter,
    const char* runtime_profile
) {
    return adapter != nullptr &&
           adapter->set_runtime_profile(runtime_profile);
}

void litert_lm_adapter_unload_model(LiteRtLmAdapter* adapter) {
    if (adapter != nullptr) {
        adapter->unload_model();
    }
}

std::string litert_lm_adapter_infer_note(
    LiteRtLmAdapter* adapter,
    const std::string& input_text
) {
    return adapter == nullptr
        ? unavailable_error_json()
        : adapter->infer_note(input_text);
}

std::string litert_lm_adapter_infer_chat(
    LiteRtLmAdapter* adapter,
    const std::string& prompt_text
) {
    return adapter == nullptr
        ? unavailable_error_json()
        : adapter->infer_chat(prompt_text);
}

std::string litert_lm_adapter_infer_chat_stream(
    LiteRtLmAdapter* adapter,
    const std::string& prompt_text,
    const std::function<void(const std::string&)>& on_chunk
) {
    return adapter == nullptr
        ? unavailable_error_json()
        : adapter->infer_chat_stream(prompt_text, on_chunk);
}

std::string litert_lm_adapter_probe_backend(
    LiteRtLmAdapter* adapter,
    const char* model_path,
    const char* backend_type
) {
    return adapter == nullptr
        ? std::string("{\"available\":false,\"compatible\":false,\"reason\":\"") +
              escape_json(kLiteRtLmUnavailableReason) +
              "\"}"
        : adapter->probe_backend(model_path, backend_type);
}

std::string litert_lm_adapter_benchmark_backend(
    LiteRtLmAdapter* adapter,
    const char* model_path,
    const char* backend_type,
    const char* prompt_text,
    const char* operation_mode,
    int max_gen_tokens
) {
    return adapter == nullptr
        ? std::string("{\"success\":false,\"error\":\"") +
              escape_json(kLiteRtLmUnavailableReason) +
              "\"}"
        : adapter->benchmark_backend(
              model_path,
              backend_type,
              prompt_text,
              operation_mode,
              max_gen_tokens
          );
}

const char* litert_lm_adapter_last_error(LiteRtLmAdapter* adapter) {
    return adapter == nullptr ? kLiteRtLmUnavailableReason : adapter->last_error_c_str();
}

void litert_lm_adapter_request_global_cancel() {
    LiteRtLmAdapter::request_global_cancel();
}

}  // namespace ai_core
