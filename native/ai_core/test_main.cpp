#include "include/ai_api.h"

#include <iostream>
#include <string>

namespace {

bool contains(const std::string& haystack, const std::string& needle) {
    return haystack.find(needle) != std::string::npos;
}

int fail(ai_handle_t handle, const std::string& message) {
    std::cerr << message << "\n";
    ai_shutdown(handle);
    return 1;
}

}  // namespace

int main() {
    ai_handle_t handle = nullptr;
    if (ai_init(&handle) != 0 || handle == nullptr) {
        std::cerr << "Init failed\n";
        return 1;
    }

    const char* runtime_info = ai_runtime_info();
    if (runtime_info == nullptr) {
        return fail(handle, "Runtime info should not be null");
    }
    const std::string runtime_info_payload(runtime_info);
    if (!contains(runtime_info_payload, "\"supportsLiteRtLmRuntime\":")) {
        return fail(handle, "Runtime info should expose LiteRT capability");
    }

    char* probe_json = nullptr;
    if (ai_probe_backend(
            handle,
            "C:\\fake\\gemma-4-E2B-it.litertlm",
            "android_litert_lm",
            &probe_json
        ) != 0 || probe_json == nullptr) {
        return fail(handle, "LiteRT-LM probe call failed");
    }

    const std::string probe_payload(probe_json);
    ai_free_string(probe_json);
    if (!contains(probe_payload, "\"available\":false")) {
        return fail(handle, "LiteRT-LM probe should report available=false");
    }
    if (!contains(probe_payload, "\"compatible\":false")) {
        return fail(handle, "LiteRT-LM probe should report compatible=false");
    }
    if (!contains(probe_payload, "\"reason\":\"")) {
        return fail(handle, "LiteRT-LM probe should include a concrete reason");
    }

    char* benchmark_json = nullptr;
    if (ai_benchmark_backend(
            handle,
            "C:\\fake\\gemma-4-E2B-it.litertlm",
            "android_litert_lm",
            "standard",
            "{}",
            "chat",
            32,
            &benchmark_json
        ) != 0 || benchmark_json == nullptr) {
        return fail(handle, "LiteRT-LM benchmark call failed");
    }

    const std::string benchmark_payload(benchmark_json);
    ai_free_string(benchmark_json);
    if (!contains(benchmark_payload, "\"success\":false")) {
        return fail(handle, "LiteRT-LM benchmark should report success=false");
    }
    if (!contains(benchmark_payload, "\"error\":\"")) {
        return fail(handle, "LiteRT-LM benchmark should include a concrete error");
    }

    const char* last_error = ai_last_error(handle);
    if (last_error == nullptr || std::string(last_error).empty()) {
        return fail(handle, "LiteRT-LM benchmark should surface a last_error");
    }

    ai_shutdown(handle);
    std::cout << "LiteRT-LM host smoke test passed\n";
    return 0;
}
