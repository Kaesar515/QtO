#include "ai_api.h"
#include "engine/llama_adapter.cpp" // Simple inclusion for this architecture
#include <string>
#include <cstring>

using namespace ai_core;

extern "C" {

AI_API int ai_init(ai_handle_t* out_handle) {
    *out_handle = new LlamaAdapter();
    return 0;
}

AI_API int ai_shutdown(ai_handle_t handle) {
    if (handle) {
        delete static_cast<LlamaAdapter*>(handle);
    }
    return 0;
}

AI_API int ai_load_model(ai_handle_t handle, const char* model_path) {
    if (!handle) return -1;
    auto adapter = static_cast<LlamaAdapter*>(handle);
    return adapter->load_model(model_path) ? 0 : -2;
}

AI_API int ai_process_note(
    ai_handle_t handle,
    const char* input_text,
    char** output_json
) {
    if (!handle || !input_text) return -1;
    auto adapter = static_cast<LlamaAdapter*>(handle);
    std::string result = adapter->infer(input_text);
    *output_json = strdup(result.c_str());
    return 0;
}

AI_API void ai_free_string(char* str) {
    if (str) free(str);
}

}
