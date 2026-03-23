#include <string>
#include <cstring>
#include <cstdlib>
#include <cstdio>
#include <sys/stat.h>
#include <fcntl.h>
#include "../include/ai_api.h"
#include "engine/llama_adapter.cpp"

#ifdef __ANDROID__
#include <android/log.h>

static void llama_log_callback(enum ggml_log_level level, const char * text, void * user_data) {
    if (level == GGML_LOG_LEVEL_ERROR) {
        __android_log_print(ANDROID_LOG_ERROR, "AiCore", "%s", text);
    } else if (level == GGML_LOG_LEVEL_WARN) {
        __android_log_print(ANDROID_LOG_WARN, "AiCore", "%s", text);
    } else {
        __android_log_print(ANDROID_LOG_INFO, "AiCore", "%s", text);
    }
}
#endif

using namespace ai_core;

extern "C" {

AI_API int ai_init(ai_handle_t* out_handle) {
#ifdef __ANDROID__
    llama_log_set(llama_log_callback, nullptr);
#endif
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
    std::string result = adapter->infer_note(input_text);
    *output_json = strdup(result.c_str());
    return 0;
}

AI_API int ai_process_chat(
    ai_handle_t handle,
    const char* prompt_text,
    char** output_text
) {
    if (!handle || !prompt_text) return -1;
    auto adapter = static_cast<LlamaAdapter*>(handle);
    std::string result = adapter->infer_chat(prompt_text);
    *output_text = strdup(result.c_str());
    return 0;
}

AI_API const char* ai_last_error(ai_handle_t handle) {
    if (!handle) return nullptr;
    auto adapter = static_cast<LlamaAdapter*>(handle);
    return adapter->last_error_c_str();
}

AI_API void ai_free_string(char* str) {
    if (str) free(str);
}

AI_API void ai_setup_logging(const char* log_file_path) {
#ifndef __ANDROID__
    if (log_file_path) {
        freopen(log_file_path, "a+", stdout);
        freopen(log_file_path, "a+", stderr);
        
        setvbuf(stdout, NULL, _IONBF, 0);
        setvbuf(stderr, NULL, _IONBF, 0);
        
        printf("\n--- AI Native Logging Initialized ---\n");
    }
#else
    __android_log_print(ANDROID_LOG_INFO, "AiCore", "Native Logging Initialized via Logcat.");
#endif
}

}
