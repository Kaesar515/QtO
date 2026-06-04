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
typedef void (*ai_stream_callback_t)(const char* chunk_text, void* user_data);

typedef struct ai_image_input_t {
    const char* path;
    const unsigned char* bytes;
    size_t byte_count;
} ai_image_input_t;

AI_API int ai_init(ai_handle_t* out_handle);
AI_API int ai_shutdown(ai_handle_t handle);

AI_API int ai_load_model(ai_handle_t handle, const char* model_path);
AI_API int ai_load_model_with_backend(
    ai_handle_t handle,
    const char* model_path,
    const char* backend_type
);
AI_API int ai_load_model_with_backend_profile(
    ai_handle_t handle,
    const char* model_path,
    const char* backend_type,
    const char* runtime_profile
);
AI_API int ai_set_runtime_profile(
    ai_handle_t handle,
    const char* runtime_profile
);
AI_API int ai_unload_model(ai_handle_t handle);
AI_API int ai_process_note(
    ai_handle_t handle,
    const char* input_text,
    char** output_json
);
AI_API int ai_process_note_with_images(
    ai_handle_t handle,
    const char* input_text,
    const ai_image_input_t* images,
    size_t image_count,
    char** output_json
);
AI_API int ai_process_chat(
    ai_handle_t handle,
    const char* prompt_text,
    char** output_text
);
AI_API int ai_process_chat_with_images(
    ai_handle_t handle,
    const char* prompt_text,
    const ai_image_input_t* images,
    size_t image_count,
    char** output_text
);
AI_API int ai_process_chat_stream(
    ai_handle_t handle,
    const char* prompt_text,
    ai_stream_callback_t callback,
    void* user_data,
    char** output_text
);
AI_API int ai_process_chat_stream_with_images(
    ai_handle_t handle,
    const char* prompt_text,
    const ai_image_input_t* images,
    size_t image_count,
    ai_stream_callback_t callback,
    void* user_data,
    char** output_text
);
AI_API int ai_probe_backend(
    ai_handle_t handle,
    const char* model_path,
    const char* backend_type,
    char** output_json
);
AI_API int ai_benchmark_backend(
    ai_handle_t handle,
    const char* model_path,
    const char* backend_type,
    const char* runtime_profile,
    const char* prompt_text,
    const char* operation_mode,
    int max_gen_tokens,
    char** output_json
);
AI_API int ai_cancel_active_inference(void);
AI_API const char* ai_runtime_info(void);

AI_API const char* ai_last_error(ai_handle_t handle);
AI_API void ai_free_string(char* str);
AI_API void ai_setup_logging(const char* log_file_path);

#ifdef __cplusplus
}
#endif

#endif // AI_API_H
