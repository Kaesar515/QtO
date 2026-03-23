#ifndef AI_API_H
#define AI_API_H

#ifdef __cplusplus
extern "C" {
#endif

#if defined(_WIN32)
#define AI_API __declspec(dllexport)
#else
#define AI_API __attribute__((visibility("default")))
#endif

typedef void* ai_handle_t;

AI_API int ai_init(ai_handle_t* out_handle);
AI_API int ai_shutdown(ai_handle_t handle);

AI_API int ai_load_model(ai_handle_t handle, const char* model_path);
AI_API int ai_process_note(
    ai_handle_t handle,
    const char* input_text,
    char** output_json
);
AI_API int ai_process_chat(
    ai_handle_t handle,
    const char* prompt_text,
    char** output_text
);

AI_API const char* ai_last_error(ai_handle_t handle);
AI_API void ai_free_string(char* str);
AI_API void ai_setup_logging(const char* log_file_path);

#ifdef __cplusplus
}
#endif

#endif // AI_API_H
