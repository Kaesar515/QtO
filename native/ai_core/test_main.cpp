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
    if (!contains(probe_payload, "LiteRT-LM is not packaged/implemented in this repo snapshot.")) {
        return fail(handle, "LiteRT-LM probe should include the stub reason");
    }

    char* benchmark_json = nullptr;
    if (ai_benchmark_backend(
            handle,
            "C:\\fake\\gemma-4-E2B-it.litertlm",
            "android_litert_lm",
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
    if (!contains(benchmark_payload, "LiteRT-LM is not packaged/implemented in this repo snapshot.")) {
        return fail(handle, "LiteRT-LM benchmark should include the stub reason");
    }

    const char* last_error = ai_last_error(handle);
    if (last_error == nullptr ||
        !contains(last_error, "LiteRT-LM is not packaged/implemented in this repo snapshot.")) {
        return fail(handle, "LiteRT-LM benchmark should surface the stub reason as last_error");
    }

    ai_shutdown(handle);
    std::cout << "LiteRT-LM stub smoke test passed\n";
    return 0;
}
