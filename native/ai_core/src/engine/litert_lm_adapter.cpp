#include "litert_lm_adapter.h"

#include "../../include/prompt_templates.h"
#include "../platform/native_library_loader.h"
#include "../../third_party/llama.cpp/vendor/nlohmann/json.hpp"

#if defined(MINDFLOW_ENABLE_LITERT_LM) && MINDFLOW_ENABLE_LITERT_LM
#include "../../third_party/litert_lm/c/engine.h"
#endif

#ifdef __ANDROID__
#include <android/log.h>
#include <cerrno>
#include <sys/resource.h>
#include <unistd.h>
#endif

#include <algorithm>
#include <array>
#include <cctype>
#include <chrono>
#include <cmath>
#include <condition_variable>
#include <cstdio>
#include <cstring>
#include <filesystem>
#include <functional>
#include <memory>
#include <mutex>
#include <sstream>
#include <string>
#include <sys/stat.h>
#include <utility>
#include <vector>

namespace ai_core {

void native_log_write_raw(const std::string& message);

namespace {

constexpr const char* kLiteRtLmBackendType = "android_litert_lm";
constexpr const char* kLiteRtLmUnavailableReason =
    "LiteRT-LM is not enabled in this native build.";

#if defined(_WIN32)
constexpr const char* kLiteRtLmCoreLibraryName = "litert_lm_c_api.dll";
constexpr const char* kLiteRtRequiredRuntimeLibraryName = "libLiteRt.dll";
constexpr const char* kLiteRtRequiredSupportLibraryName =
    "libGemmaModelConstraintProvider.dll";
#else
constexpr const char* kLiteRtLmCoreLibraryName = "liblitert_lm_c_api.so";
constexpr const char* kLiteRtRequiredRuntimeLibraryName = nullptr;
constexpr const char* kLiteRtRequiredSupportLibraryName =
    "libGemmaModelConstraintProvider.so";
#endif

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

#if defined(MINDFLOW_ENABLE_LITERT_LM) && MINDFLOW_ENABLE_LITERT_LM

using json = nlohmann::json;

void ai_core_info(const std::string& message);
void ai_core_warn(const std::string& message);

std::mutex g_active_session_mutex;
LiteRtLmSession* g_active_session = nullptr;
LiteRtLmConversation* g_active_conversation = nullptr;

struct LiteRtLmApi {
    std::mutex mutex;
    void* handle = nullptr;
    std::vector<void*> support_library_handles;
    bool load_attempted = false;
    bool available = false;
    std::string unavailable_reason;

    using SetMinLogLevelFn = void (*)(int);
    using EngineSettingsCreateFn = LiteRtLmEngineSettings* (*)(const char*, const char*, const char*, const char*);
    using EngineSettingsDeleteFn = void (*)(LiteRtLmEngineSettings*);
    using EngineSettingsSetMaxNumTokensFn = void (*)(LiteRtLmEngineSettings*, int);
    using EngineSettingsSetParallelFileSectionLoadingFn = void (*)(LiteRtLmEngineSettings*, bool);
    using EngineCreateFn = LiteRtLmEngine* (*)(const LiteRtLmEngineSettings*);
    using EngineDeleteFn = void (*)(LiteRtLmEngine*);
    using EngineCreateSessionFn = LiteRtLmSession* (*)(LiteRtLmEngine*, LiteRtLmSessionConfig*);
    using SessionConfigCreateFn = LiteRtLmSessionConfig* (*)();
    using SessionConfigDeleteFn = void (*)(LiteRtLmSessionConfig*);
    using SessionConfigSetApplyPromptTemplateFn = void (*)(LiteRtLmSessionConfig*, bool);
    using SessionConfigSetMaxOutputTokensFn = void (*)(LiteRtLmSessionConfig*, int);
    using SessionConfigSetSamplerParamsFn = void (*)(LiteRtLmSessionConfig*, const LiteRtLmSamplerParams*);
    using ConversationConfigCreateFn = LiteRtLmConversationConfig* (*)();
    using ConversationConfigDeleteFn = void (*)(LiteRtLmConversationConfig*);
    using ConversationConfigSetSessionConfigFn = void (*)(LiteRtLmConversationConfig*, const LiteRtLmSessionConfig*);
    using ConversationConfigSetSystemMessageFn = void (*)(LiteRtLmConversationConfig*, const char*);
    using ConversationCreateFn = LiteRtLmConversation* (*)(LiteRtLmEngine*, LiteRtLmConversationConfig*);
    using ConversationDeleteFn = void (*)(LiteRtLmConversation*);
    using ConversationSendMessageFn = LiteRtLmJsonResponse* (*)(LiteRtLmConversation*, const char*, const char*);
    using ConversationSendMessageStreamFn = int (*)(LiteRtLmConversation*, const char*, const char*, LiteRtLmStreamCallback, void*);
    using ConversationRenderMessageToStringFn = const char* (*)(LiteRtLmConversation*, const char*);
    using ConversationCancelProcessFn = void (*)(LiteRtLmConversation*);
    using ConversationGetBenchmarkInfoFn = LiteRtLmBenchmarkInfo* (*)(LiteRtLmConversation*);
    using SessionDeleteFn = void (*)(LiteRtLmSession*);
    using SessionGenerateContentFn = LiteRtLmResponses* (*)(LiteRtLmSession*, const LiteRtLmInputData*, size_t);
    using SessionGenerateContentStreamFn = int (*)(LiteRtLmSession*, const LiteRtLmInputData*, size_t, LiteRtLmStreamCallback, void*);
    using SessionRunPrefillFn = int (*)(LiteRtLmSession*, const LiteRtLmInputData*, size_t);
    using SessionRunDecodeFn = LiteRtLmResponses* (*)(LiteRtLmSession*);
    using SessionCancelProcessFn = void (*)(LiteRtLmSession*);
    using SessionGetBenchmarkInfoFn = LiteRtLmBenchmarkInfo* (*)(LiteRtLmSession*);
    using ResponsesDeleteFn = void (*)(LiteRtLmResponses*);
    using ResponsesGetNumCandidatesFn = int (*)(const LiteRtLmResponses*);
    using ResponsesGetResponseTextAtFn = const char* (*)(const LiteRtLmResponses*, int);
    using JsonResponseDeleteFn = void (*)(LiteRtLmJsonResponse*);
    using JsonResponseGetStringFn = const char* (*)(const LiteRtLmJsonResponse*);
    using BenchmarkInfoDeleteFn = void (*)(LiteRtLmBenchmarkInfo*);
    using BenchmarkInfoGetTimeToFirstTokenFn = double (*)(const LiteRtLmBenchmarkInfo*);
    using BenchmarkInfoGetTotalInitTimeInSecondFn = double (*)(const LiteRtLmBenchmarkInfo*);
    using BenchmarkInfoGetNumPrefillTurnsFn = int (*)(const LiteRtLmBenchmarkInfo*);
    using BenchmarkInfoGetNumDecodeTurnsFn = int (*)(const LiteRtLmBenchmarkInfo*);
    using BenchmarkInfoGetPrefillTokenCountAtFn = int (*)(const LiteRtLmBenchmarkInfo*, int);
    using BenchmarkInfoGetPrefillTokensPerSecAtFn = double (*)(const LiteRtLmBenchmarkInfo*, int);
    using BenchmarkInfoGetDecodeTokenCountAtFn = int (*)(const LiteRtLmBenchmarkInfo*, int);
    using BenchmarkInfoGetDecodeTokensPerSecAtFn = double (*)(const LiteRtLmBenchmarkInfo*, int);

    SetMinLogLevelFn set_min_log_level = nullptr;
    EngineSettingsCreateFn engine_settings_create = nullptr;
    EngineSettingsDeleteFn engine_settings_delete = nullptr;
    EngineSettingsSetMaxNumTokensFn engine_settings_set_max_num_tokens = nullptr;
    EngineSettingsSetParallelFileSectionLoadingFn engine_settings_set_parallel_file_section_loading = nullptr;
    EngineCreateFn engine_create = nullptr;
    EngineDeleteFn engine_delete = nullptr;
    EngineCreateSessionFn engine_create_session = nullptr;
    SessionConfigCreateFn session_config_create = nullptr;
    SessionConfigDeleteFn session_config_delete = nullptr;
    SessionConfigSetApplyPromptTemplateFn session_config_set_apply_prompt_template = nullptr;
    SessionConfigSetMaxOutputTokensFn session_config_set_max_output_tokens = nullptr;
    SessionConfigSetSamplerParamsFn session_config_set_sampler_params = nullptr;
    ConversationConfigCreateFn conversation_config_create = nullptr;
    ConversationConfigDeleteFn conversation_config_delete = nullptr;
    ConversationConfigSetSessionConfigFn conversation_config_set_session_config = nullptr;
    ConversationConfigSetSystemMessageFn conversation_config_set_system_message = nullptr;
    ConversationCreateFn conversation_create = nullptr;
    ConversationDeleteFn conversation_delete = nullptr;
    ConversationSendMessageFn conversation_send_message = nullptr;
    ConversationSendMessageStreamFn conversation_send_message_stream = nullptr;
    ConversationRenderMessageToStringFn conversation_render_message_to_string = nullptr;
    ConversationCancelProcessFn conversation_cancel_process = nullptr;
    ConversationGetBenchmarkInfoFn conversation_get_benchmark_info = nullptr;
    SessionDeleteFn session_delete = nullptr;
    SessionGenerateContentFn session_generate_content = nullptr;
    SessionGenerateContentStreamFn session_generate_content_stream = nullptr;
    SessionRunPrefillFn session_run_prefill = nullptr;
    SessionRunDecodeFn session_run_decode = nullptr;
    SessionCancelProcessFn session_cancel_process = nullptr;
    SessionGetBenchmarkInfoFn session_get_benchmark_info = nullptr;
    ResponsesDeleteFn responses_delete = nullptr;
    ResponsesGetNumCandidatesFn responses_get_num_candidates = nullptr;
    ResponsesGetResponseTextAtFn responses_get_response_text_at = nullptr;
    JsonResponseDeleteFn json_response_delete = nullptr;
    JsonResponseGetStringFn json_response_get_string = nullptr;
    BenchmarkInfoDeleteFn benchmark_info_delete = nullptr;
    BenchmarkInfoGetTimeToFirstTokenFn benchmark_info_get_time_to_first_token = nullptr;
    BenchmarkInfoGetTotalInitTimeInSecondFn benchmark_info_get_total_init_time_in_second = nullptr;
    BenchmarkInfoGetNumPrefillTurnsFn benchmark_info_get_num_prefill_turns = nullptr;
    BenchmarkInfoGetNumDecodeTurnsFn benchmark_info_get_num_decode_turns = nullptr;
    BenchmarkInfoGetPrefillTokenCountAtFn benchmark_info_get_prefill_token_count_at = nullptr;
    BenchmarkInfoGetPrefillTokensPerSecAtFn benchmark_info_get_prefill_tokens_per_sec_at = nullptr;
    BenchmarkInfoGetDecodeTokenCountAtFn benchmark_info_get_decode_token_count_at = nullptr;
    BenchmarkInfoGetDecodeTokensPerSecAtFn benchmark_info_get_decode_tokens_per_sec_at = nullptr;
};

LiteRtLmApi& litert_api() {
    static LiteRtLmApi api;
    return api;
}

bool resolve_litert_symbol(
    void* handle,
    const char* symbol_name,
    void** target,
    std::string* error
) {
    return resolve_native_library_symbol(handle, symbol_name, target, error);
}

bool load_litert_support_library(
    LiteRtLmApi& api,
    const char* library_name,
    bool required,
    std::string* error
) {
    void* handle = nullptr;
    if (!open_native_library(library_name, &handle, error)) {
        const std::string failure =
            std::string("LiteRT-LM support library failed to load: ") +
            library_name + " -> " +
            (error != nullptr ? *error : "unknown loader error");
        if (required) {
            if (error != nullptr) {
                *error = failure;
            }
            return false;
        }
        ai_core_warn(failure);
        return true;
    }

    api.support_library_handles.push_back(handle);
    ai_core_info(
        std::string("LiteRT-LM support library loaded: ") + library_name
    );
    return true;
}

void close_loaded_litert_libraries(LiteRtLmApi& api) {
    for (auto iterator = api.support_library_handles.rbegin();
         iterator != api.support_library_handles.rend();
         ++iterator) {
        close_native_library(*iterator);
    }
    api.support_library_handles.clear();
    if (api.handle != nullptr) {
        close_native_library(api.handle);
        api.handle = nullptr;
    }
}

bool ensure_litert_api_loaded(std::string* error) {
    auto& api = litert_api();
    std::lock_guard<std::mutex> lock(api.mutex);
    if (api.available) {
        if (error != nullptr) {
            error->clear();
        }
        return true;
    }
    if (api.load_attempted) {
        if (error != nullptr) {
            *error = api.unavailable_reason;
        }
        return false;
    }

    api.load_attempted = true;
#if defined(_WIN32)
    if (!load_litert_support_library(
            api,
            kLiteRtRequiredRuntimeLibraryName,
            true,
            &api.unavailable_reason
        )) {
        if (error != nullptr) {
            *error = api.unavailable_reason;
        }
        return false;
    }
#endif

    if (!open_native_library(
            kLiteRtLmCoreLibraryName,
            &api.handle,
            &api.unavailable_reason
        )) {
        api.unavailable_reason =
            std::string("LiteRT-LM runtime failed to load: ") +
            api.unavailable_reason;
        close_loaded_litert_libraries(api);
        if (error != nullptr) {
            *error = api.unavailable_reason;
        }
        return false;
    }
    ai_core_info(
        std::string("LiteRT-LM core runtime loaded: ") +
        kLiteRtLmCoreLibraryName
    );

    const std::array<const char*, 1> required_support_libraries = {
        kLiteRtRequiredSupportLibraryName,
    };
    for (const char* library_name : required_support_libraries) {
        if (!load_litert_support_library(
                api,
                library_name,
                true,
                &api.unavailable_reason
            )) {
            close_loaded_litert_libraries(api);
            if (error != nullptr) {
                *error = api.unavailable_reason;
            }
            return false;
        }
    }

#if defined(_WIN32)
    const std::array<const char*, 2> optional_support_libraries = {
        "libLiteRtTopKWebGpuSampler.dll",
        "libLiteRtWebGpuAccelerator.dll",
    };
#else
    const std::array<const char*, 5> optional_support_libraries = {
        "libLiteRtGpuAccelerator.so",
        "libLiteRtOpenClAccelerator.so",
        "libLiteRtTopKOpenClSampler.so",
        "libLiteRtTopKWebGpuSampler.so",
        "libLiteRtWebGpuAccelerator.so",
    };
#endif
    for (const char* library_name : optional_support_libraries) {
        if (!load_litert_support_library(
                api,
                library_name,
                false,
                nullptr
            )) {
            close_loaded_litert_libraries(api);
            if (error != nullptr) {
                *error = api.unavailable_reason;
            }
            return false;
        }
    }

    struct SymbolBinding {
        const char* name;
        void** target;
    };
    SymbolBinding bindings[] = {
        {"litert_lm_set_min_log_level", reinterpret_cast<void**>(&api.set_min_log_level)},
        {"litert_lm_engine_settings_create", reinterpret_cast<void**>(&api.engine_settings_create)},
        {"litert_lm_engine_settings_delete", reinterpret_cast<void**>(&api.engine_settings_delete)},
        {"litert_lm_engine_settings_set_max_num_tokens", reinterpret_cast<void**>(&api.engine_settings_set_max_num_tokens)},
        {"litert_lm_engine_settings_set_parallel_file_section_loading", reinterpret_cast<void**>(&api.engine_settings_set_parallel_file_section_loading)},
        {"litert_lm_engine_create", reinterpret_cast<void**>(&api.engine_create)},
        {"litert_lm_engine_delete", reinterpret_cast<void**>(&api.engine_delete)},
        {"litert_lm_engine_create_session", reinterpret_cast<void**>(&api.engine_create_session)},
        {"litert_lm_session_config_create", reinterpret_cast<void**>(&api.session_config_create)},
        {"litert_lm_session_config_delete", reinterpret_cast<void**>(&api.session_config_delete)},
        {"litert_lm_session_config_set_apply_prompt_template", reinterpret_cast<void**>(&api.session_config_set_apply_prompt_template)},
        {"litert_lm_session_config_set_max_output_tokens", reinterpret_cast<void**>(&api.session_config_set_max_output_tokens)},
        {"litert_lm_session_config_set_sampler_params", reinterpret_cast<void**>(&api.session_config_set_sampler_params)},
        {"litert_lm_conversation_config_create", reinterpret_cast<void**>(&api.conversation_config_create)},
        {"litert_lm_conversation_config_delete", reinterpret_cast<void**>(&api.conversation_config_delete)},
        {"litert_lm_conversation_config_set_session_config", reinterpret_cast<void**>(&api.conversation_config_set_session_config)},
        {"litert_lm_conversation_config_set_system_message", reinterpret_cast<void**>(&api.conversation_config_set_system_message)},
        {"litert_lm_conversation_create", reinterpret_cast<void**>(&api.conversation_create)},
        {"litert_lm_conversation_delete", reinterpret_cast<void**>(&api.conversation_delete)},
        {"litert_lm_conversation_send_message", reinterpret_cast<void**>(&api.conversation_send_message)},
        {"litert_lm_conversation_send_message_stream", reinterpret_cast<void**>(&api.conversation_send_message_stream)},
        {"litert_lm_conversation_render_message_to_string", reinterpret_cast<void**>(&api.conversation_render_message_to_string)},
        {"litert_lm_conversation_cancel_process", reinterpret_cast<void**>(&api.conversation_cancel_process)},
        {"litert_lm_conversation_get_benchmark_info", reinterpret_cast<void**>(&api.conversation_get_benchmark_info)},
        {"litert_lm_session_delete", reinterpret_cast<void**>(&api.session_delete)},
        {"litert_lm_session_generate_content", reinterpret_cast<void**>(&api.session_generate_content)},
        {"litert_lm_session_generate_content_stream", reinterpret_cast<void**>(&api.session_generate_content_stream)},
        {"litert_lm_session_run_prefill", reinterpret_cast<void**>(&api.session_run_prefill)},
        {"litert_lm_session_run_decode", reinterpret_cast<void**>(&api.session_run_decode)},
        {"litert_lm_session_cancel_process", reinterpret_cast<void**>(&api.session_cancel_process)},
        {"litert_lm_session_get_benchmark_info", reinterpret_cast<void**>(&api.session_get_benchmark_info)},
        {"litert_lm_responses_delete", reinterpret_cast<void**>(&api.responses_delete)},
        {"litert_lm_responses_get_num_candidates", reinterpret_cast<void**>(&api.responses_get_num_candidates)},
        {"litert_lm_responses_get_response_text_at", reinterpret_cast<void**>(&api.responses_get_response_text_at)},
        {"litert_lm_json_response_delete", reinterpret_cast<void**>(&api.json_response_delete)},
        {"litert_lm_json_response_get_string", reinterpret_cast<void**>(&api.json_response_get_string)},
        {"litert_lm_benchmark_info_delete", reinterpret_cast<void**>(&api.benchmark_info_delete)},
        {"litert_lm_benchmark_info_get_time_to_first_token", reinterpret_cast<void**>(&api.benchmark_info_get_time_to_first_token)},
        {"litert_lm_benchmark_info_get_total_init_time_in_second", reinterpret_cast<void**>(&api.benchmark_info_get_total_init_time_in_second)},
        {"litert_lm_benchmark_info_get_num_prefill_turns", reinterpret_cast<void**>(&api.benchmark_info_get_num_prefill_turns)},
        {"litert_lm_benchmark_info_get_num_decode_turns", reinterpret_cast<void**>(&api.benchmark_info_get_num_decode_turns)},
        {"litert_lm_benchmark_info_get_prefill_token_count_at", reinterpret_cast<void**>(&api.benchmark_info_get_prefill_token_count_at)},
        {"litert_lm_benchmark_info_get_prefill_tokens_per_sec_at", reinterpret_cast<void**>(&api.benchmark_info_get_prefill_tokens_per_sec_at)},
        {"litert_lm_benchmark_info_get_decode_token_count_at", reinterpret_cast<void**>(&api.benchmark_info_get_decode_token_count_at)},
        {"litert_lm_benchmark_info_get_decode_tokens_per_sec_at", reinterpret_cast<void**>(&api.benchmark_info_get_decode_tokens_per_sec_at)},
    };

    for (const auto& binding : bindings) {
        if (!resolve_litert_symbol(api.handle, binding.name, binding.target, &api.unavailable_reason)) {
            close_loaded_litert_libraries(api);
            if (error != nullptr) {
                *error = api.unavailable_reason;
            }
            return false;
        }
    }

    api.available = true;
    api.unavailable_reason.clear();
    if (error != nullptr) {
        error->clear();
    }
    return true;
}

#define litert_lm_set_min_log_level litert_api().set_min_log_level
#define litert_lm_engine_settings_create litert_api().engine_settings_create
#define litert_lm_engine_settings_delete litert_api().engine_settings_delete
#define litert_lm_engine_settings_set_max_num_tokens litert_api().engine_settings_set_max_num_tokens
#define litert_lm_engine_settings_set_parallel_file_section_loading litert_api().engine_settings_set_parallel_file_section_loading
#define litert_lm_engine_create litert_api().engine_create
#define litert_lm_engine_delete litert_api().engine_delete
#define litert_lm_engine_create_session litert_api().engine_create_session
#define litert_lm_session_config_create litert_api().session_config_create
#define litert_lm_session_config_delete litert_api().session_config_delete
#define litert_lm_session_config_set_apply_prompt_template litert_api().session_config_set_apply_prompt_template
#define litert_lm_session_config_set_max_output_tokens litert_api().session_config_set_max_output_tokens
#define litert_lm_session_config_set_sampler_params litert_api().session_config_set_sampler_params
#define litert_lm_conversation_config_create litert_api().conversation_config_create
#define litert_lm_conversation_config_delete litert_api().conversation_config_delete
#define litert_lm_conversation_config_set_session_config litert_api().conversation_config_set_session_config
#define litert_lm_conversation_config_set_system_message litert_api().conversation_config_set_system_message
#define litert_lm_conversation_create litert_api().conversation_create
#define litert_lm_conversation_delete litert_api().conversation_delete
#define litert_lm_conversation_send_message litert_api().conversation_send_message
#define litert_lm_conversation_send_message_stream litert_api().conversation_send_message_stream
#define litert_lm_conversation_render_message_to_string litert_api().conversation_render_message_to_string
#define litert_lm_conversation_cancel_process litert_api().conversation_cancel_process
#define litert_lm_conversation_get_benchmark_info litert_api().conversation_get_benchmark_info
#define litert_lm_session_delete litert_api().session_delete
#define litert_lm_session_generate_content litert_api().session_generate_content
#define litert_lm_session_generate_content_stream litert_api().session_generate_content_stream
#define litert_lm_session_run_prefill litert_api().session_run_prefill
#define litert_lm_session_run_decode litert_api().session_run_decode
#define litert_lm_session_cancel_process litert_api().session_cancel_process
#define litert_lm_session_get_benchmark_info litert_api().session_get_benchmark_info
#define litert_lm_responses_delete litert_api().responses_delete
#define litert_lm_responses_get_num_candidates litert_api().responses_get_num_candidates
#define litert_lm_responses_get_response_text_at litert_api().responses_get_response_text_at
#define litert_lm_json_response_delete litert_api().json_response_delete
#define litert_lm_json_response_get_string litert_api().json_response_get_string
#define litert_lm_benchmark_info_delete litert_api().benchmark_info_delete
#define litert_lm_benchmark_info_get_time_to_first_token litert_api().benchmark_info_get_time_to_first_token
#define litert_lm_benchmark_info_get_total_init_time_in_second litert_api().benchmark_info_get_total_init_time_in_second
#define litert_lm_benchmark_info_get_num_prefill_turns litert_api().benchmark_info_get_num_prefill_turns
#define litert_lm_benchmark_info_get_num_decode_turns litert_api().benchmark_info_get_num_decode_turns
#define litert_lm_benchmark_info_get_prefill_token_count_at litert_api().benchmark_info_get_prefill_token_count_at
#define litert_lm_benchmark_info_get_prefill_tokens_per_sec_at litert_api().benchmark_info_get_prefill_tokens_per_sec_at
#define litert_lm_benchmark_info_get_decode_token_count_at litert_api().benchmark_info_get_decode_token_count_at
#define litert_lm_benchmark_info_get_decode_tokens_per_sec_at litert_api().benchmark_info_get_decode_tokens_per_sec_at

void ai_core_log(const char* level, const std::string& message) {
    const std::string formatted =
        std::string("[AiCore][") + level + "] " + message + "\n";
#ifdef __ANDROID__
    const int android_level = std::string(level) == "E"
        ? ANDROID_LOG_ERROR
        : (std::string(level) == "W" ? ANDROID_LOG_WARN : ANDROID_LOG_INFO);
    __android_log_print(android_level, "AiCore", "%s", message.c_str());
#else
    fprintf(stderr, "%s", formatted.c_str());
    fflush(stderr);
#endif
    native_log_write_raw(formatted);
}

void ai_core_info(const std::string& message) {
    ai_core_log("I", message);
}

void ai_core_warn(const std::string& message) {
    ai_core_log("W", message);
}

void ai_core_error(const std::string& message) {
    ai_core_log("E", message);
}

bool is_litert_lm_backend(const char* backend_type) {
    return backend_type != nullptr &&
           std::string(backend_type) == kLiteRtLmBackendType;
}

std::string trim_copy(const std::string& value) {
    size_t start = 0;
    while (start < value.size() &&
           std::isspace(static_cast<unsigned char>(value[start]))) {
        start++;
    }
    size_t end = value.size();
    while (end > start &&
           std::isspace(static_cast<unsigned char>(value[end - 1]))) {
        end--;
    }
    return value.substr(start, end - start);
}

std::string runtime_profile_value(
    const std::string& runtime_profile,
    const std::string& key
) {
    const std::string marker = key + "=";
    const size_t start = runtime_profile.find(marker);
    if (start == std::string::npos) {
        return "";
    }

    const size_t value_start = start + marker.size();
    const size_t value_end = runtime_profile.find(';', value_start);
    if (value_end == std::string::npos) {
        return runtime_profile.substr(value_start);
    }

    return runtime_profile.substr(value_start, value_end - value_start);
}

bool file_exists(const std::string& path) {
#if defined(_WIN32)
    if (path.empty()) {
        return false;
    }
    std::error_code error;
    const auto fs_path = std::filesystem::u8path(path);
    return std::filesystem::exists(fs_path, error) &&
        std::filesystem::is_regular_file(fs_path, error);
#else
    struct stat info {};
    return !path.empty() && stat(path.c_str(), &info) == 0;
#endif
}

double model_size_mb(const char* path) {
    if (path == nullptr || path[0] == '\0') {
        return 0.0;
    }
#if defined(_WIN32)
    std::error_code error;
    const auto fs_path = std::filesystem::u8path(path);
    const auto size = std::filesystem::file_size(fs_path, error);
    if (error || size == static_cast<uintmax_t>(-1) || size == 0) {
        return 0.0;
    }
    return static_cast<double>(size) / (1024.0 * 1024.0);
#else
    struct stat info {};
    if (stat(path, &info) != 0 || info.st_size <= 0) {
        return 0.0;
    }
    return static_cast<double>(info.st_size) / (1024.0 * 1024.0);
#endif
}

std::string basename_from_path(const std::string& path) {
    const size_t separator = path.find_last_of("/\\");
    if (separator == std::string::npos) {
        return path;
    }
    return path.substr(separator + 1);
}

std::string lowercase_copy(const std::string& value) {
    std::string lowered = value;
    for (char& ch : lowered) {
        ch = static_cast<char>(std::tolower(static_cast<unsigned char>(ch)));
    }
    return lowered;
}

bool is_gemma3_model_name(const std::string& model_name) {
    const std::string lowered = lowercase_copy(model_name);
    return lowered.find("gemma3") != std::string::npos ||
        lowered.find("gemma-3") != std::string::npos;
}

int default_context_tokens_for_model(
    const std::string& model_path,
    const std::string& runtime_profile
) {
    const std::string explicit_context =
        runtime_profile_value(runtime_profile, "litert_context");

    if (!explicit_context.empty()) {
        const int parsed = std::atoi(explicit_context.c_str());
        if (parsed >= 512 && parsed <= 4096) {
            return parsed;
        }
    }

    const std::string name = basename_from_path(model_path);
    if (is_gemma3_model_name(name)) {
        return 1536;
    }

    return 2048;
}

int stream_timeout_ms_for_runtime_profile(
    const std::string& runtime_profile,
    int fallback_ms
) {
    const std::string raw_timeout =
        runtime_profile_value(runtime_profile, "litert_timeout_ms");
    if (raw_timeout.empty()) {
        return fallback_ms;
    }
    const int parsed = std::atoi(raw_timeout.c_str());
    if (parsed < 30000) {
        return 30000;
    }
    if (parsed > 240000) {
        return 240000;
    }
    return parsed;
}

bool prompt_likely_exceeds_context(
    const std::string& prompt,
    int max_output_tokens,
    int context_tokens
) {
    const int estimated_prompt_tokens =
        static_cast<int>((prompt.size() + 2) / 3);

    return estimated_prompt_tokens + max_output_tokens + 128 > context_tokens;
}

std::string note_operation_mode_from_payload(const std::string& input_text) {
    try {
        const json decoded = json::parse(input_text);
        if (!decoded.is_object()) {
            return "refine_only_note";
        }
        const auto found = decoded.find("operation_mode");
        if (found == decoded.end() || !found->is_string()) {
            return "refine_only_note";
        }
        return found->get<std::string>();
    } catch (...) {
        return "refine_only_note";
    }
}

int note_max_gen_for_operation(const std::string& operation_mode) {
    if (operation_mode == "refine_only_note") {
        return 176;
    }
    if (operation_mode == "extract_actions") {
        return 192;
    }
    return 224;
}

struct ParsedChatMessage {
    std::string role;
    std::string content;
};

struct ParsedChatPayload {
    std::string system_prompt;
    std::vector<ParsedChatMessage> conversation;
};

struct ParsedMultimodalChatPayload {
    std::string system_prompt;
    std::string user_text;
    std::string ocr_text;
    std::string attachment_path;
    std::string attachment_mime_type;
    bool direct_reply_only = false;
};

bool parse_chat_payload(const std::string& input, ParsedChatPayload& payload) {
    try {
        const json decoded = json::parse(input);
        if (!decoded.is_object()) {
            return false;
        }

        if (decoded.contains("system_prompt") &&
            decoded.at("system_prompt").is_string()) {
            payload.system_prompt =
                decoded.at("system_prompt").get<std::string>();
        }

        if (!decoded.contains("conversation") ||
            !decoded.at("conversation").is_array()) {
            return false;
        }

        for (const auto& entry : decoded.at("conversation")) {
            if (!entry.is_object() || !entry.contains("role") ||
                !entry.contains("content")) {
                continue;
            }
            if (!entry.at("role").is_string() ||
                !entry.at("content").is_string()) {
                continue;
            }
            const std::string role = entry.at("role").get<std::string>();
            if (role != "system" && role != "user" && role != "assistant") {
                continue;
            }
            const std::string content =
                entry.at("content").get<std::string>();
            if (content.empty()) {
                continue;
            }
            payload.conversation.push_back({role, content});
        }

        return !payload.system_prompt.empty() || !payload.conversation.empty();
    } catch (...) {
        return false;
    }
}

bool parse_multimodal_chat_payload(
    const std::string& input,
    ParsedMultimodalChatPayload& payload
) {
    try {
        const json decoded = json::parse(input);
        if (!decoded.is_object()) {
            return false;
        }

        if (decoded.contains("system_prompt") &&
            decoded.at("system_prompt").is_string()) {
            payload.system_prompt =
                decoded.at("system_prompt").get<std::string>();
        }
        if (decoded.contains("user_text") &&
            decoded.at("user_text").is_string()) {
            payload.user_text = decoded.at("user_text").get<std::string>();
        }
        if (decoded.contains("ocr_text") &&
            decoded.at("ocr_text").is_string()) {
            payload.ocr_text = decoded.at("ocr_text").get<std::string>();
        }
        if (decoded.contains("attachment_path") &&
            decoded.at("attachment_path").is_string()) {
            payload.attachment_path =
                decoded.at("attachment_path").get<std::string>();
        }
        if (decoded.contains("attachment_mime_type") &&
            decoded.at("attachment_mime_type").is_string()) {
            payload.attachment_mime_type =
                decoded.at("attachment_mime_type").get<std::string>();
        }
        if (decoded.contains("direct_reply_only") &&
            decoded.at("direct_reply_only").is_boolean()) {
            payload.direct_reply_only =
                decoded.at("direct_reply_only").get<bool>();
        }

        return !payload.system_prompt.empty() || !payload.user_text.empty() ||
            !payload.ocr_text.empty();
    } catch (...) {
        return false;
    }
}

std::string default_chat_system_prompt_for_model(const std::string& model_name) {
    if (is_gemma3_model_name(model_name)) {
        return "You are QtO, an offline productivity assistant. "
               "Reply only to the latest user message in plain text. "
               "For short greetings or simple questions, answer in one short sentence. "
               "Do not emit code, markdown fences, role labels, or synthetic multi-turn transcripts "
               "unless the user explicitly asks for them.";
    }
    return "You are QtO, an offline productivity assistant. "
           "Reply directly to the latest user message in plain text. "
           "Keep answers concise unless the user asks for more detail. "
           "Do not emit code, role labels, or synthetic multi-turn transcripts "
           "unless the user explicitly asks for them.";
}

std::string flatten_chat_payload(
    const ParsedChatPayload& payload,
    const std::string& model_name
) {
    std::ostringstream buffer;
    buffer << "System:\n"
           << (payload.system_prompt.empty()
                   ? default_chat_system_prompt_for_model(model_name)
                   : payload.system_prompt)
           << "\n\n";
    for (const auto& message : payload.conversation) {
        if (message.role == "assistant") {
            buffer << "Assistant:\n";
        } else if (message.role == "system") {
            buffer << "System:\n";
        } else {
            buffer << "User:\n";
        }
        buffer << message.content << "\n\n";
    }
    buffer << "Assistant:\n";
    return buffer.str();
}

std::string base64_encode(const std::string& bytes) {
    static constexpr char table[] =
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

    std::string output;
    output.reserve(((bytes.size() + 2) / 3) * 4);

    size_t index = 0;
    while (index + 3 <= bytes.size()) {
        const unsigned char b0 = static_cast<unsigned char>(bytes[index++]);
        const unsigned char b1 = static_cast<unsigned char>(bytes[index++]);
        const unsigned char b2 = static_cast<unsigned char>(bytes[index++]);
        output.push_back(table[b0 >> 2]);
        output.push_back(table[((b0 & 0x03) << 4) | (b1 >> 4)]);
        output.push_back(table[((b1 & 0x0f) << 2) | (b2 >> 6)]);
        output.push_back(table[b2 & 0x3f]);
    }

    if (index < bytes.size()) {
        const unsigned char b0 = static_cast<unsigned char>(bytes[index++]);
        output.push_back(table[b0 >> 2]);
        if (index < bytes.size()) {
            const unsigned char b1 = static_cast<unsigned char>(bytes[index++]);
            output.push_back(table[((b0 & 0x03) << 4) | (b1 >> 4)]);
            output.push_back(table[(b1 & 0x0f) << 2]);
            output.push_back('=');
        } else {
            output.push_back(table[(b0 & 0x03) << 4]);
            output.push_back('=');
            output.push_back('=');
        }
    }

    return output;
}

std::string build_note_prompt(
    const std::string& input_text,
    const std::string& operation_mode
) {
    return std::string("System:\n") +
           note_system_prompt_body_for_operation(operation_mode) +
           "\nUser JSON:\n" +
           input_text +
           PROMPT_SUFFIX +
           JSON_RESPONSE_PREFIX;
}

std::string build_note_conversation_user_text(const std::string& input_text) {
    return std::string("User JSON:\n") +
           input_text +
           PROMPT_SUFFIX +
           JSON_RESPONSE_PREFIX;
}

std::string build_chat_prompt(
    const std::string& input_text,
    const std::string& model_name
) {
    ParsedChatPayload payload;
    if (!parse_chat_payload(input_text, payload)) {
        payload.system_prompt = default_chat_system_prompt_for_model(model_name);
        const std::string trimmed_input = trim_copy(input_text);
        if (!trimmed_input.empty()) {
            payload.conversation.push_back({"user", trimmed_input});
        }
    }
    return flatten_chat_payload(payload, model_name);
}

std::string ensure_note_json_prefix(const std::string& response_text) {
    const std::string trimmed = trim_copy(response_text);
    if (trimmed.empty()) {
        return trimmed;
    }
    return trimmed.front() == '{' ? trimmed : std::string("{") + trimmed;
}

std::vector<const char*> ordered_executor_backends_for_profile(
    const std::string& runtime_profile
) {
    const std::string executor =
        runtime_profile_value(runtime_profile, "litert_executor");

    if (runtime_profile.find("background_low_impact") != std::string::npos) {
        return {"cpu"};
    }

    if (executor == "cpu") {
        return {"cpu", "gpu"};
    }

    if (executor == "gpu") {
        return {"gpu", "cpu"};
    }

    return {"gpu", "cpu"};
}

std::vector<std::string> ordered_vision_backends_for_profile(
    const std::string& runtime_profile,
    const std::string& text_executor_backend
) {
    const std::string explicit_vision =
        runtime_profile_value(runtime_profile, "litert_vision_executor");

    if (explicit_vision == "cpu") {
        return {"cpu"};
    }
    if (explicit_vision == "gpu") {
        return {"gpu", "cpu"};
    }

    if (runtime_profile.find("background_low_impact") != std::string::npos) {
        return {"cpu"};
    }

    if (text_executor_backend == "gpu") {
        return {"gpu", "cpu"};
    }

    return {"gpu", "cpu"};
}

bool runtime_profile_requests_low_impact_thread(
    const std::string& runtime_profile
) {
    return runtime_profile.find("background_low_impact") != std::string::npos;
}

bool is_note_operation_mode(const std::string& operation_mode) {
    return operation_mode == "refine_only_note" ||
        operation_mode == "extract_actions";
}

#ifdef __ANDROID__
class ScopedLowImpactThreadPriority {
public:
    explicit ScopedLowImpactThreadPriority(bool enabled) {
        if (!enabled) {
            return;
        }
        thread_id_ = gettid();
        errno = 0;
        const int current_priority = getpriority(PRIO_PROCESS, thread_id_);
        if (current_priority == -1 && errno != 0) {
            return;
        }
        original_priority_ = current_priority;
        const int target_priority = std::max(current_priority, 10);
        if (target_priority == current_priority) {
            requested_ = true;
            return;
        }
        if (setpriority(PRIO_PROCESS, thread_id_, target_priority) == 0) {
            requested_ = true;
            applied_ = true;
            target_priority_ = target_priority;
        }
    }

    ~ScopedLowImpactThreadPriority() {
        if (!applied_) {
            return;
        }
        setpriority(PRIO_PROCESS, thread_id_, original_priority_);
    }

    bool requested() const { return requested_; }
    bool applied() const { return applied_; }
    int target_priority() const { return target_priority_; }

private:
    bool requested_ = false;
    bool applied_ = false;
    int original_priority_ = 0;
    int target_priority_ = 0;
    pid_t thread_id_ = 0;
};
#else
class ScopedLowImpactThreadPriority {
public:
    explicit ScopedLowImpactThreadPriority(bool enabled) : requested_(enabled) {}

    bool requested() const { return requested_; }
    bool applied() const { return false; }
    int target_priority() const { return 0; }

private:
    bool requested_ = false;
};
#endif

LiteRtLmSamplerParams conservative_refine_note_sampler() {
    LiteRtLmSamplerParams params{};
    params.type = kLiteRtLmSamplerTypeTopP;
    params.top_k = 16;
    params.top_p = 0.90f;
    params.temperature = 0.05f;
    params.seed = 7;
    return params;
}

bool is_conservative_refine_sampler(const LiteRtLmSamplerParams& params) {
    return params.type == kLiteRtLmSamplerTypeTopP &&
        params.top_k == 16 &&
        std::abs(params.top_p - 0.90f) < 0.0001f &&
        std::abs(params.temperature - 0.05f) < 0.0001f;
}

std::string sampler_kind_label(const LiteRtLmSamplerParams& params) {
    if (params.type == kLiteRtLmSamplerTypeGreedy) {
        return "greedy";
    }
    if (is_conservative_refine_sampler(params)) {
        return "conservative_refine";
    }
    if (params.type == kLiteRtLmSamplerTypeTopP) {
        return "top_p";
    }
    return "unknown";
}

LiteRtLmSamplerParams sampler_for_note_operation(
    const std::string& operation_mode,
    const std::string& executor_backend
) {
    LiteRtLmSamplerParams params{};
    if (operation_mode == "refine_only_note" && executor_backend == "cpu") {
        return conservative_refine_note_sampler();
    }
    if (operation_mode == "refine_only_note") {
        params.type = kLiteRtLmSamplerTypeGreedy;
        params.top_k = 1;
        params.top_p = 1.0f;
        params.temperature = 0.0f;
        params.seed = 7;
        return params;
    }

    params.type = kLiteRtLmSamplerTypeTopP;
    params.top_k = 40;
    params.top_p = 0.95f;
    params.temperature = 0.10f;
    params.seed = 7;
    return params;
}

LiteRtLmSamplerParams sampler_for_chat() {
    LiteRtLmSamplerParams params{};
    params.type = kLiteRtLmSamplerTypeTopP;
    params.top_k = 40;
    params.top_p = 0.95f;
    params.temperature = 0.20f;
    params.seed = 7;
    return params;
}

LiteRtLmSamplerParams sampler_for_chat_model(const std::string& model_name) {
    if (!is_gemma3_model_name(model_name)) {
        return sampler_for_chat();
    }

    LiteRtLmSamplerParams params{};
    params.type = kLiteRtLmSamplerTypeTopP;
    params.top_k = 4;
    params.top_p = 0.65f;
    params.temperature = 0.03f;
    params.seed = 7;
    return params;
}

int chat_max_output_tokens_for_model(const std::string& model_name) {
    return is_gemma3_model_name(model_name) ? 48 : 192;
}

bool prompt_requests_code(const std::string& prompt_text) {
    const std::string lowered = lowercase_copy(prompt_text);
    return lowered.find("```") != std::string::npos ||
        lowered.find(" code") != std::string::npos ||
        lowered.find("python") != std::string::npos ||
        lowered.find("script") != std::string::npos ||
        lowered.find("function") != std::string::npos ||
        lowered.find("class ") != std::string::npos;
}

bool starts_with(const std::string& text, const std::string& prefix) {
    return text.size() >= prefix.size() &&
        text.compare(0, prefix.size(), prefix) == 0;
}

bool is_probable_code_line(const std::string& line) {
    const std::string trimmed = trim_copy(line);
    if (trimmed.empty()) {
        return false;
    }

    const std::string lowered = lowercase_copy(trimmed);
    return starts_with(lowered, "```") ||
        starts_with(lowered, "import ") ||
        starts_with(lowered, "from ") ||
        starts_with(lowered, "def ") ||
        starts_with(lowered, "class ") ||
        starts_with(lowered, "if __name__") ||
        starts_with(lowered, "sys.exit") ||
        starts_with(lowered, "print(") ||
        starts_with(lowered, "function ") ||
        starts_with(lowered, "const ") ||
        starts_with(lowered, "let ") ||
        starts_with(lowered, "var ") ||
        starts_with(lowered, "#include ");
}

bool prompt_is_brief_greeting(const std::string& prompt_text) {
    const std::string lowered = lowercase_copy(trim_copy(prompt_text));
    return lowered == "hi" ||
        lowered == "hi!" ||
        lowered == "hello" ||
        lowered == "hello!" ||
        lowered == "hey" ||
        lowered == "hey!" ||
        lowered == "good morning" ||
        lowered == "good evening";
}

std::string strip_leading_role_label(const std::string& response_text) {
    const std::array<std::string, 3> role_prefixes = {
        "Assistant:",
        "assistant:",
        "Reply:",
    };
    for (const auto& prefix : role_prefixes) {
        if (starts_with(response_text, prefix)) {
            return trim_copy(response_text.substr(prefix.size()));
        }
    }
    return response_text;
}

std::string truncate_to_sentence_budget(
    const std::string& response_text,
    size_t max_chars
) {
    if (response_text.size() <= max_chars) {
        return response_text;
    }
    size_t sentence_end = std::string::npos;
    for (size_t i = 0; i < response_text.size() && i < max_chars; ++i) {
        const char ch = response_text[i];
        if (ch == '.' || ch == '!' || ch == '?') {
            sentence_end = i + 1;
            break;
        }
    }
    if (sentence_end != std::string::npos) {
        return trim_copy(response_text.substr(0, sentence_end));
    }
    return trim_copy(response_text.substr(0, max_chars));
}

std::string strip_unrequested_code_tail(const std::string& response_text) {
    std::istringstream input(response_text);
    std::ostringstream kept;
    std::string line;
    bool has_kept_natural_line = false;
    bool wrote_any_line = false;
    while (std::getline(input, line)) {
        if (is_probable_code_line(line) && has_kept_natural_line) {
            break;
        }
        if (wrote_any_line) {
            kept << "\n";
        }
        kept << line;
        wrote_any_line = true;
        if (!trim_copy(line).empty() && !is_probable_code_line(line)) {
            has_kept_natural_line = true;
        }
    }
    return trim_copy(kept.str());
}

std::string sanitize_chat_response(
    const std::string& model_name,
    const std::string& prompt_text,
    const std::string& response_text
) {
    std::string sanitized = trim_copy(response_text);
    if (sanitized.empty()) {
        return sanitized;
    }
    sanitized = strip_leading_role_label(sanitized);

    const std::array<std::string, 3> synthetic_turn_markers = {
        "\nUser:",
        "\nAssistant:",
        "\nSystem:",
    };
    for (const auto& marker : synthetic_turn_markers) {
        const size_t marker_pos = sanitized.find(marker);
        if (marker_pos != std::string::npos) {
            sanitized = sanitized.substr(0, marker_pos);
        }
    }

    if (!prompt_requests_code(prompt_text)) {
        const size_t code_fence_pos = sanitized.find("```");
        if (code_fence_pos != std::string::npos) {
            sanitized = sanitized.substr(0, code_fence_pos);
        }
        sanitized = strip_unrequested_code_tail(sanitized);
    }

    if (is_gemma3_model_name(model_name) && prompt_is_brief_greeting(prompt_text)) {
        sanitized = truncate_to_sentence_budget(sanitized, 120);
    }

    return trim_copy(sanitized);
}

using EngineSettingsPtr = std::unique_ptr<
    LiteRtLmEngineSettings,
    LiteRtLmApi::EngineSettingsDeleteFn>;
using EnginePtr =
    std::unique_ptr<LiteRtLmEngine, LiteRtLmApi::EngineDeleteFn>;
using SessionConfigPtr = std::unique_ptr<
    LiteRtLmSessionConfig,
    LiteRtLmApi::SessionConfigDeleteFn>;
using SessionPtr =
    std::unique_ptr<LiteRtLmSession, LiteRtLmApi::SessionDeleteFn>;
using ResponsesPtr =
    std::unique_ptr<LiteRtLmResponses, LiteRtLmApi::ResponsesDeleteFn>;
using BenchmarkInfoPtr = std::unique_ptr<
    LiteRtLmBenchmarkInfo,
    LiteRtLmApi::BenchmarkInfoDeleteFn>;
using ConversationConfigPtr = std::unique_ptr<
    LiteRtLmConversationConfig,
    LiteRtLmApi::ConversationConfigDeleteFn>;
using ConversationPtr = std::unique_ptr<
    LiteRtLmConversation,
    LiteRtLmApi::ConversationDeleteFn>;
using JsonResponsePtr = std::unique_ptr<
    LiteRtLmJsonResponse,
    LiteRtLmApi::JsonResponseDeleteFn>;

struct EngineCreateAttempt {
    bool force_max_num_tokens;
    bool parallel_file_section_loading;
    const char* label;
};

std::vector<EngineCreateAttempt> engine_create_attempts_for_text_profile(
    const std::string& runtime_profile
) {
    (void)runtime_profile;
    return {
        EngineCreateAttempt{false, true, "model_defaults_parallel"},
        EngineCreateAttempt{false, false, "model_defaults_serial"},
        EngineCreateAttempt{true, true, "forced_tokens_parallel"},
    };
}

EngineSettingsPtr create_engine_settings(
    const char* model_path,
    const char* executor_backend,
    const char* vision_executor_backend,
    int max_num_tokens,
    bool force_max_num_tokens,
    bool parallel_file_section_loading
) {
    EngineSettingsPtr settings(
        litert_lm_engine_settings_create(
            model_path,
            executor_backend,
            vision_executor_backend,
            nullptr
        ),
        litert_lm_engine_settings_delete
    );
    if (!settings) {
        return settings;
    }

    if (force_max_num_tokens && max_num_tokens > 0) {
        litert_lm_engine_settings_set_max_num_tokens(
            settings.get(),
            max_num_tokens
        );
    }
    litert_lm_engine_settings_set_parallel_file_section_loading(
        settings.get(),
        parallel_file_section_loading
    );
    return settings;
}

SessionConfigPtr create_text_session_config(
    int max_output_tokens,
    const LiteRtLmSamplerParams& sampler_params
) {
    SessionConfigPtr config(
        litert_lm_session_config_create(),
        litert_lm_session_config_delete
    );
    if (!config) {
        return config;
    }

    litert_lm_session_config_set_apply_prompt_template(config.get(), false);
    litert_lm_session_config_set_max_output_tokens(
        config.get(),
        max_output_tokens
    );
    litert_lm_session_config_set_sampler_params(
        config.get(),
        &sampler_params
    );
    return config;
}

SessionConfigPtr create_multimodal_session_config(
    int max_output_tokens,
    const LiteRtLmSamplerParams& sampler_params
) {
    SessionConfigPtr config(
        litert_lm_session_config_create(),
        litert_lm_session_config_delete
    );
    if (!config) {
        return config;
    }

    litert_lm_session_config_set_apply_prompt_template(config.get(), true);
    litert_lm_session_config_set_max_output_tokens(
        config.get(),
        max_output_tokens
    );
    litert_lm_session_config_set_sampler_params(
        config.get(),
        &sampler_params
    );
    return config;
}

class ActiveSessionScope {
public:
    explicit ActiveSessionScope(LiteRtLmSession* session) : session_(session) {
        std::lock_guard<std::mutex> lock(g_active_session_mutex);
        g_active_session = session_;
    }

    ~ActiveSessionScope() {
        std::lock_guard<std::mutex> lock(g_active_session_mutex);
        if (g_active_session == session_) {
            g_active_session = nullptr;
        }
    }

private:
    LiteRtLmSession* session_;
};

class ActiveConversationScope {
public:
    explicit ActiveConversationScope(LiteRtLmConversation* conversation)
        : conversation_(conversation) {
        std::lock_guard<std::mutex> lock(g_active_session_mutex);
        g_active_conversation = conversation_;
    }

    ~ActiveConversationScope() {
        std::lock_guard<std::mutex> lock(g_active_session_mutex);
        if (g_active_conversation == conversation_) {
            g_active_conversation = nullptr;
        }
    }

private:
    LiteRtLmConversation* conversation_;
};

struct BenchmarkMetrics {
    int prompt_ms = 0;
    int first_token_ms = 0;
    double decode_ms_per_token = 0.0;
    int generated_tokens = 0;
    int total_ms = 0;
};

BenchmarkMetrics benchmark_metrics_from_session(
    LiteRtLmSession* session,
    int fallback_total_ms
) {
    BenchmarkMetrics metrics;
    metrics.total_ms = fallback_total_ms;

    BenchmarkInfoPtr benchmark_info(
        litert_lm_session_get_benchmark_info(session),
        litert_lm_benchmark_info_delete
    );
    if (!benchmark_info) {
        return metrics;
    }

    metrics.first_token_ms = static_cast<int>(std::llround(
        litert_lm_benchmark_info_get_time_to_first_token(benchmark_info.get()) *
        1000.0
    ));

    double prompt_ms = 0.0;
    const int prefill_turns =
        litert_lm_benchmark_info_get_num_prefill_turns(benchmark_info.get());
    for (int i = 0; i < prefill_turns; ++i) {
        const int token_count =
            litert_lm_benchmark_info_get_prefill_token_count_at(
                benchmark_info.get(),
                i
            );
        const double tokens_per_sec =
            litert_lm_benchmark_info_get_prefill_tokens_per_sec_at(
                benchmark_info.get(),
                i
            );
        if (token_count > 0 && tokens_per_sec > 0.0) {
            prompt_ms +=
                (static_cast<double>(token_count) / tokens_per_sec) * 1000.0;
        }
    }
    metrics.prompt_ms = static_cast<int>(std::llround(prompt_ms));

    double decode_total_ms = 0.0;
    const int decode_turns =
        litert_lm_benchmark_info_get_num_decode_turns(benchmark_info.get());
    for (int i = 0; i < decode_turns; ++i) {
        const int token_count =
            litert_lm_benchmark_info_get_decode_token_count_at(
                benchmark_info.get(),
                i
            );
        const double tokens_per_sec =
            litert_lm_benchmark_info_get_decode_tokens_per_sec_at(
                benchmark_info.get(),
                i
            );
        metrics.generated_tokens += token_count > 0 ? token_count : 0;
        if (token_count > 0 && tokens_per_sec > 0.0) {
            decode_total_ms +=
                (static_cast<double>(token_count) / tokens_per_sec) * 1000.0;
        }
    }

    if (metrics.generated_tokens > 0 && decode_total_ms > 0.0) {
        metrics.decode_ms_per_token =
            decode_total_ms / static_cast<double>(metrics.generated_tokens);
    }

    if (metrics.total_ms <= 0) {
        const double init_ms = std::llround(
            litert_lm_benchmark_info_get_total_init_time_in_second(
                benchmark_info.get()
            ) * 1000.0
        );
        metrics.total_ms = static_cast<int>(init_ms) + metrics.prompt_ms +
            static_cast<int>(std::llround(decode_total_ms));
    }

    return metrics;
}

BenchmarkMetrics benchmark_metrics_from_conversation(
    LiteRtLmConversation* conversation,
    int fallback_total_ms
) {
    BenchmarkMetrics metrics;
    metrics.total_ms = fallback_total_ms;

    BenchmarkInfoPtr benchmark_info(
        litert_lm_conversation_get_benchmark_info(conversation),
        litert_lm_benchmark_info_delete
    );
    if (!benchmark_info) {
        return metrics;
    }

    metrics.first_token_ms = static_cast<int>(std::llround(
        litert_lm_benchmark_info_get_time_to_first_token(benchmark_info.get()) *
        1000.0
    ));

    double prompt_ms = 0.0;
    const int prefill_turns =
        litert_lm_benchmark_info_get_num_prefill_turns(benchmark_info.get());
    for (int i = 0; i < prefill_turns; ++i) {
        const int token_count =
            litert_lm_benchmark_info_get_prefill_token_count_at(
                benchmark_info.get(),
                i
            );
        const double tokens_per_sec =
            litert_lm_benchmark_info_get_prefill_tokens_per_sec_at(
                benchmark_info.get(),
                i
            );
        if (token_count > 0 && tokens_per_sec > 0.0) {
            prompt_ms +=
                (static_cast<double>(token_count) / tokens_per_sec) * 1000.0;
        }
    }
    metrics.prompt_ms = static_cast<int>(std::llround(prompt_ms));

    double decode_total_ms = 0.0;
    const int decode_turns =
        litert_lm_benchmark_info_get_num_decode_turns(benchmark_info.get());
    for (int i = 0; i < decode_turns; ++i) {
        const int token_count =
            litert_lm_benchmark_info_get_decode_token_count_at(
                benchmark_info.get(),
                i
            );
        const double tokens_per_sec =
            litert_lm_benchmark_info_get_decode_tokens_per_sec_at(
                benchmark_info.get(),
                i
            );
        metrics.generated_tokens += token_count > 0 ? token_count : 0;
        if (token_count > 0 && tokens_per_sec > 0.0) {
            decode_total_ms +=
                (static_cast<double>(token_count) / tokens_per_sec) * 1000.0;
        }
    }

    if (metrics.generated_tokens > 0 && decode_total_ms > 0.0) {
        metrics.decode_ms_per_token =
            decode_total_ms / static_cast<double>(metrics.generated_tokens);
    }

    if (metrics.total_ms <= 0) {
        const double init_ms = std::llround(
            litert_lm_benchmark_info_get_total_init_time_in_second(
                benchmark_info.get()
            ) * 1000.0
        );
        metrics.total_ms = static_cast<int>(init_ms) + metrics.prompt_ms +
            static_cast<int>(std::llround(decode_total_ms));
    }

    return metrics;
}

struct GenerationResult {
    bool success = false;
    std::string text;
    std::string error;
    BenchmarkMetrics metrics;
};

bool is_nullish_generation_error(const std::string& error) {
    return error == "LiteRT-LM generation returned no response." ||
        error == "LiteRT-LM generation returned zero candidates." ||
        error == "LiteRT-LM generation returned an empty candidate." ||
        error == "LiteRT-LM decode returned no response." ||
        error == "LiteRT-LM stream generation produced no response.";
}

struct StreamCollectState {
    std::mutex mutex;
    std::condition_variable condition;
    bool done = false;
    std::string text;
    std::string error;
};

struct StreamForwardState {
    std::mutex mutex;
    std::condition_variable condition;
    bool done = false;
    std::string text;
    std::string error;
    std::vector<std::string> pending_chunks;
    int chunk_count = 0;
    int first_chunk_ms = -1;
    std::chrono::steady_clock::time_point started_at;
};

void stream_collect_callback(
    void* callback_data,
    const char* chunk,
    bool is_final,
    const char* error_msg
) {
    if (callback_data == nullptr) {
        return;
    }
    auto* state = static_cast<StreamCollectState*>(callback_data);
    std::lock_guard<std::mutex> lock(state->mutex);
    if (chunk != nullptr && chunk[0] != '\0') {
        state->text += chunk;
    }
    if (error_msg != nullptr && error_msg[0] != '\0') {
        state->error = error_msg;
    }
    if (is_final) {
        state->done = true;
        state->condition.notify_all();
    }
}

void stream_forward_callback(
    void* callback_data,
    const char* chunk,
    bool is_final,
    const char* error_msg
) {
    if (callback_data == nullptr) {
        return;
    }

    auto* state = static_cast<StreamForwardState*>(callback_data);
    std::lock_guard<std::mutex> lock(state->mutex);

    if (chunk != nullptr && chunk[0] != '\0') {
        if (state->chunk_count == 0) {
            const auto now = std::chrono::steady_clock::now();
            state->first_chunk_ms = static_cast<int>(
                std::chrono::duration_cast<std::chrono::milliseconds>(
                    now - state->started_at
                ).count()
            );
        }
        state->chunk_count += 1;
        state->text += chunk;
        state->pending_chunks.emplace_back(chunk);
    }

    if (error_msg != nullptr && error_msg[0] != '\0') {
        state->error = error_msg;
    }

    if (is_final) {
        state->done = true;
    }

    state->condition.notify_all();
}

std::vector<LiteRtLmInputData> build_input_data_entries(
    const std::string& prompt_text,
    const std::vector<LiteRtLmImageInput>& images
) {
    std::vector<LiteRtLmInputData> input_data_entries;
    input_data_entries.reserve((images.size() * 2) + 1);
    for (const auto& image : images) {
        if (image.bytes.empty()) {
            continue;
        }
        input_data_entries.push_back(LiteRtLmInputData{
            kLiteRtLmInputDataTypeImage,
            image.bytes.data(),
            image.bytes.size(),
        });
        input_data_entries.push_back(LiteRtLmInputData{
            kLiteRtLmInputDataTypeImageEnd,
            nullptr,
            0,
        });
    }
    input_data_entries.push_back(LiteRtLmInputData{
        kLiteRtLmInputDataTypeText,
        prompt_text.c_str(),
        prompt_text.size(),
    });
    return input_data_entries;
}

ParsedMultimodalChatPayload parse_multimodal_chat_payload_or_fallback(
    const std::string& prompt_text,
    const std::string& model_name
) {
    ParsedMultimodalChatPayload payload;
    if (parse_multimodal_chat_payload(prompt_text, payload)) {
        if (payload.system_prompt.empty()) {
            payload.system_prompt = default_chat_system_prompt_for_model(
                model_name
            );
        }
        return payload;
    }

    payload.system_prompt = default_chat_system_prompt_for_model(model_name);
    payload.user_text = trim_copy(prompt_text);
    return payload;
}

std::string build_multimodal_user_text(
    const ParsedMultimodalChatPayload& payload
) {
    std::ostringstream buffer;
    if (payload.direct_reply_only) {
        buffer << "Answer with only the final reply in plain text. "
               << "One or two short sentences.\n\n";
    }

    const std::string trimmed_user_text = trim_copy(payload.user_text);
    if (!trimmed_user_text.empty()) {
        buffer << trimmed_user_text;
    } else {
        buffer << "Describe the attached image briefly.";
    }

    const std::string trimmed_ocr_text = trim_copy(payload.ocr_text);
    if (!trimmed_ocr_text.empty()) {
        buffer << "\n\nOCR text from image:\n" << trimmed_ocr_text;
    }

    return trim_copy(buffer.str());
}

std::string build_conversation_system_message_json(
    const std::string& system_prompt
) {
    return json{
        {"role", "system"},
        {"content", json::array({
            {
                {"type", "text"},
                {"text", system_prompt}
            }
        })}
    }.dump();
}

std::vector<std::pair<std::string, std::string>>
build_conversation_user_message_json_candidates(
    const ParsedMultimodalChatPayload& payload,
    const std::vector<LiteRtLmImageInput>& images
) {
    const std::string user_text = trim_copy(payload.user_text).empty()
        ? "Describe the attached image briefly."
        : trim_copy(payload.user_text);
    const std::string attachment_path = trim_copy(payload.attachment_path);

    std::vector<std::pair<std::string, std::string>> candidates;

    json official_path_content = json::array({
        {
            {"type", "text"},
            {"text", user_text}
        }
    });
    const auto append_path_part = [&](const std::string& path_value) {
        official_path_content.push_back({
            {"type", "image"},
            {"path", path_value}
        });
    };
    if (!attachment_path.empty() && file_exists(attachment_path)) {
        append_path_part(attachment_path);
    }
    for (const auto& image : images) {
        if (image.path.empty() || image.path == attachment_path) {
            continue;
        }
        if (!file_exists(image.path)) {
            continue;
        }
        append_path_part(image.path);
    }
    if (official_path_content.size() > 1) {
        candidates.push_back({
            "official_path",
            json{
                {"role", "user"},
                {"content", official_path_content}
            }.dump()
        });
    }

    json official_blob_content = json::array({
        {
            {"type", "text"},
            {"text", user_text}
        }
    });
    for (const auto& image : images) {
        if (image.bytes.empty()) {
            continue;
        }
        official_blob_content.push_back({
            {"type", "image"},
            {"blob", base64_encode(image.bytes)}
        });
    }
    if (official_blob_content.size() > 1) {
        candidates.push_back({
            "official_blob",
            json{
                {"role", "user"},
                {"content", official_blob_content}
            }.dump()
        });
    }
    return candidates;
}

std::string try_extract_text_from_conversation_json(
    const json& value
) {
    if (value.is_string()) {
        return trim_copy(value.get<std::string>());
    }
    if (value.is_array()) {
        std::ostringstream buffer;
        for (const auto& entry : value) {
            const std::string text = try_extract_text_from_conversation_json(entry);
            if (text.empty()) {
                continue;
            }
            if (buffer.tellp() > 0) {
                buffer << "\n";
            }
            buffer << text;
        }
        return trim_copy(buffer.str());
    }
    if (!value.is_object()) {
        return {};
    }

    static const std::array<const char*, 6> direct_string_keys = {
        "text",
        "response",
        "content",
        "output_text",
        "message",
        "result",
    };
    for (const char* key : direct_string_keys) {
        if (value.contains(key) && value.at(key).is_string()) {
            return trim_copy(value.at(key).get<std::string>());
        }
    }

    static const std::array<const char*, 7> nested_keys = {
        "message",
        "content",
        "parts",
        "candidates",
        "response",
        "result",
        "output",
    };
    for (const char* key : nested_keys) {
        if (!value.contains(key)) {
            continue;
        }
        const std::string text =
            try_extract_text_from_conversation_json(value.at(key));
        if (!text.empty()) {
            return text;
        }
    }

    return {};
}

bool try_extract_text_from_conversation_response_string(
    const std::string& raw_response,
    std::string* out_text,
    std::string* out_error
) {
    const std::string trimmed = trim_copy(raw_response);
    if (trimmed.empty()) {
        if (out_error != nullptr) {
            *out_error = "LiteRT-LM conversation response was empty.";
        }
        return false;
    }

    try {
        const json decoded = json::parse(trimmed);
        if (decoded.is_object() &&
            decoded.contains("error") &&
            decoded.at("error").is_string()) {
            if (out_error != nullptr) {
                *out_error = decoded.at("error").get<std::string>();
            }
            return false;
        }

        const std::string extracted =
            try_extract_text_from_conversation_json(decoded);
        if (!extracted.empty()) {
            if (out_text != nullptr) {
                *out_text = extracted;
            }
            return true;
        }
    } catch (...) {
        if (out_text != nullptr) {
            *out_text = trimmed;
        }
        return true;
    }

    if (out_error != nullptr) {
        *out_error =
            "LiteRT-LM conversation response JSON had no extractable text.";
    }
    return false;
}

bool validate_conversation_message_render(
    LiteRtLmConversation* conversation,
    const std::string& message_json,
    std::string* rendered_or_error
) {
    if (litert_lm_conversation_render_message_to_string == nullptr) {
        if (rendered_or_error != nullptr) {
            *rendered_or_error =
                "Conversation render symbol is unavailable.";
        }
        return false;
    }

    const char* rendered = litert_lm_conversation_render_message_to_string(
        conversation,
        message_json.c_str()
    );
    if (rendered == nullptr) {
        if (rendered_or_error != nullptr) {
            *rendered_or_error =
                "conversation_render_message_to_string returned null";
        }
        return false;
    }

    if (rendered_or_error != nullptr) {
        *rendered_or_error = rendered;
    }
    return true;
}

GenerationResult run_generation_stream_collect(
    LiteRtLmEngine* engine,
    const std::string& prompt_text,
    int max_output_tokens,
    const LiteRtLmSamplerParams& sampler_params,
    const std::string& runtime_profile
) {
    GenerationResult result;
    if (engine == nullptr) {
        result.error = "LiteRT-LM engine is not initialized.";
        return result;
    }

    SessionConfigPtr config =
        create_text_session_config(max_output_tokens, sampler_params);
    if (!config) {
        result.error = "Failed to create LiteRT-LM session config.";
        return result;
    }

    SessionPtr session(
        litert_lm_engine_create_session(engine, config.get()),
        litert_lm_session_delete
    );
    if (!session) {
        result.error = "Failed to create LiteRT-LM session.";
        return result;
    }

    const std::vector<LiteRtLmImageInput> no_images;
    const std::vector<LiteRtLmInputData> input_data_entries =
        build_input_data_entries(prompt_text, no_images);

    StreamCollectState state;
    const auto started_at = std::chrono::steady_clock::now();
    ActiveSessionScope active_scope(session.get());
    const int start_result = litert_lm_session_generate_content_stream(
        session.get(),
        input_data_entries.data(),
        input_data_entries.size(),
        &stream_collect_callback,
        &state
    );
    if (start_result != 0) {
        result.error = "LiteRT-LM multimodal stream generation failed to start with code " +
            std::to_string(start_result) + ".";
        return result;
    }

    {
        std::unique_lock<std::mutex> lock(state.mutex);
        const bool completed = state.condition.wait_for(
            lock,
            std::chrono::milliseconds(
                stream_timeout_ms_for_runtime_profile(runtime_profile, 90000)
            ),
            [&state]() { return state.done; }
        );
        if (!completed) {
            result.error = "LiteRT-LM stream generation timed out.";
            return result;
        }
    }

    const auto finished_at = std::chrono::steady_clock::now();
    const int elapsed_ms = static_cast<int>(std::chrono::duration_cast<
        std::chrono::milliseconds>(finished_at - started_at).count());
    result.metrics = benchmark_metrics_from_session(session.get(), elapsed_ms);

    if (state.text.empty()) {
        result.error = state.error.empty()
            ? "LiteRT-LM stream generation produced no response."
            : state.error;
        return result;
    }

    if (!state.error.empty()) {
        ai_core_warn(
            "LiteRT-LM stream fallback completed with trailing error: " +
            state.error
        );
    }

    result.success = true;
    result.text = state.text;
    return result;
}

GenerationResult run_generation_stream_forward(
    LiteRtLmEngine* engine,
    const std::string& prompt_text,
    int max_output_tokens,
    const LiteRtLmSamplerParams& sampler_params,
    const std::string& runtime_profile,
    const std::function<void(const std::string&)>& on_chunk,
    int* forwarded_chunk_count,
    int* first_forwarded_chunk_ms
) {
    GenerationResult result;
    if (engine == nullptr) {
        result.error = "LiteRT-LM engine is not initialized.";
        return result;
    }

    SessionConfigPtr config =
        create_text_session_config(max_output_tokens, sampler_params);
    if (!config) {
        result.error = "Failed to create LiteRT-LM session config.";
        return result;
    }

    SessionPtr session(
        litert_lm_engine_create_session(engine, config.get()),
        litert_lm_session_delete
    );
    if (!session) {
        result.error = "Failed to create LiteRT-LM session.";
        return result;
    }

    const std::vector<LiteRtLmImageInput> no_images;
    const std::vector<LiteRtLmInputData> input_data_entries =
        build_input_data_entries(prompt_text, no_images);

    StreamForwardState state;
    state.started_at = std::chrono::steady_clock::now();
    ActiveSessionScope active_scope(session.get());

    const int start_result = litert_lm_session_generate_content_stream(
        session.get(),
        input_data_entries.data(),
        input_data_entries.size(),
        &stream_forward_callback,
        &state
    );
    if (start_result != 0) {
        result.error = "LiteRT-LM stream generation failed to start with code " +
            std::to_string(start_result) + ".";
        return result;
    }

    const int timeout_ms =
        stream_timeout_ms_for_runtime_profile(runtime_profile, 90000);
    int forwarded_count = 0;

    for (;;) {
        std::vector<std::string> chunks;
        bool finished = false;
        {
            std::unique_lock<std::mutex> lock(state.mutex);
            const bool ready = state.condition.wait_for(
                lock,
                std::chrono::milliseconds(timeout_ms),
                [&state]() {
                    return !state.pending_chunks.empty() || state.done;
                }
            );
            if (!ready) {
                result.error = "LiteRT-LM stream generation timed out.";
                return result;
            }
            chunks.swap(state.pending_chunks);
            finished = state.done && chunks.empty();
        }

        for (const auto& piece : chunks) {
            if (on_chunk && !piece.empty()) {
                on_chunk(piece);
            }
            forwarded_count += 1;
        }

        if (finished) {
            break;
        }
    }

    const auto finished_at = std::chrono::steady_clock::now();
    const int elapsed_ms = static_cast<int>(std::chrono::duration_cast<
        std::chrono::milliseconds>(finished_at - state.started_at).count());
    result.metrics = benchmark_metrics_from_session(session.get(), elapsed_ms);

    std::string final_text;
    std::string final_error;
    int native_chunk_count = 0;
    int native_first_chunk_ms = -1;
    {
        std::lock_guard<std::mutex> lock(state.mutex);
        final_text = state.text;
        final_error = state.error;
        native_chunk_count = state.chunk_count;
        native_first_chunk_ms = state.first_chunk_ms;
    }

    if (forwarded_chunk_count != nullptr) {
        *forwarded_chunk_count = forwarded_count;
    }
    if (first_forwarded_chunk_ms != nullptr) {
        *first_forwarded_chunk_ms = native_first_chunk_ms;
    }

    if (final_text.empty()) {
        result.error = final_error.empty()
            ? "LiteRT-LM stream generation produced no response."
            : final_error;
        return result;
    }

    if (!final_error.empty()) {
        ai_core_warn(
            "LiteRT-LM stream completed with trailing error: " + final_error
        );
    }

    ai_core_info(
        "LiteRT-LM stream forward completed native_chunks=" +
        std::to_string(native_chunk_count) +
        " forwarded_chunks=" + std::to_string(forwarded_count) +
        " first_chunk_ms=" + std::to_string(native_first_chunk_ms) +
        " response_chars=" + std::to_string(final_text.size())
    );

    result.success = true;
    result.text = final_text;
    return result;
}

GenerationResult run_generation_stream_collect(
    LiteRtLmEngine* engine,
    const std::string& prompt_text,
    const std::vector<LiteRtLmImageInput>& images,
    int max_output_tokens,
    const LiteRtLmSamplerParams& sampler_params,
    const std::string& runtime_profile
) {
    GenerationResult result;
    if (engine == nullptr) {
        result.error = "LiteRT-LM engine is not initialized.";
        return result;
    }

    SessionConfigPtr config =
        create_multimodal_session_config(max_output_tokens, sampler_params);
    if (!config) {
        result.error = "Failed to create LiteRT-LM session config.";
        return result;
    }

    SessionPtr session(
        litert_lm_engine_create_session(engine, config.get()),
        litert_lm_session_delete
    );
    if (!session) {
        result.error = "Failed to create LiteRT-LM session.";
        return result;
    }

    const std::vector<LiteRtLmInputData> input_data_entries =
        build_input_data_entries(prompt_text, images);

    StreamCollectState state;
    const auto started_at = std::chrono::steady_clock::now();
    ActiveSessionScope active_scope(session.get());
    const int start_result = litert_lm_session_generate_content_stream(
        session.get(),
        input_data_entries.data(),
        input_data_entries.size(),
        &stream_collect_callback,
        &state
    );
    if (start_result != 0) {
        result.error = "LiteRT-LM stream generation failed to start with code " +
            std::to_string(start_result) + ".";
        return result;
    }

    {
        std::unique_lock<std::mutex> lock(state.mutex);
        const bool completed = state.condition.wait_for(
            lock,
            std::chrono::milliseconds(
                stream_timeout_ms_for_runtime_profile(runtime_profile, 90000)
            ),
            [&state]() { return state.done; }
        );
        if (!completed) {
            result.error = "LiteRT-LM stream generation timed out.";
            return result;
        }
    }

    const auto finished_at = std::chrono::steady_clock::now();
    const int elapsed_ms = static_cast<int>(std::chrono::duration_cast<
        std::chrono::milliseconds>(finished_at - started_at).count());
    result.metrics = benchmark_metrics_from_session(session.get(), elapsed_ms);

    if (state.text.empty()) {
        result.error = state.error.empty()
            ? "LiteRT-LM stream generation produced no response."
            : state.error;
        return result;
    }

    if (!state.error.empty()) {
        ai_core_warn(
            "LiteRT-LM stream fallback completed with trailing error: " +
            state.error
        );
    }

    result.success = true;
    result.text = state.text;
    return result;
}

GenerationResult run_conversation_multimodal_chat_stream_collect(
    LiteRtLmEngine* engine,
    const ParsedMultimodalChatPayload& payload,
    const std::vector<LiteRtLmImageInput>& images,
    int max_output_tokens,
    const LiteRtLmSamplerParams& sampler_params,
    const std::string& runtime_profile
) {
    GenerationResult result;
    if (engine == nullptr) {
        result.error = "LiteRT-LM engine is not initialized.";
        return result;
    }

    SessionConfigPtr session_config =
        create_multimodal_session_config(max_output_tokens, sampler_params);
    if (!session_config) {
        result.error =
            "Failed to create LiteRT-LM multimodal session config.";
        return result;
    }

    ConversationConfigPtr conversation_config(
        litert_lm_conversation_config_create(),
        litert_lm_conversation_config_delete
    );
    if (!conversation_config) {
        result.error = "Failed to create LiteRT-LM conversation config.";
        return result;
    }

    litert_lm_conversation_config_set_session_config(
        conversation_config.get(),
        session_config.get()
    );
    const std::string system_prompt = payload.system_prompt.empty()
        ? default_chat_system_prompt_for_model("")
        : payload.system_prompt;
    const std::string system_message_json =
        build_conversation_system_message_json(system_prompt);
    litert_lm_conversation_config_set_system_message(
        conversation_config.get(),
        system_message_json.c_str()
    );

    ConversationPtr conversation(
        litert_lm_conversation_create(engine, conversation_config.get()),
        litert_lm_conversation_delete
    );
    if (!conversation) {
        result.error = "Failed to create LiteRT-LM conversation.";
        return result;
    }

    const auto candidates = build_conversation_user_message_json_candidates(
        payload,
        images
    );
    std::string message_json;
    std::string selected_schema;
    std::string rendered;
    std::string render_error;
    for (const auto& candidate : candidates) {
        std::string candidate_rendered;
        if (!validate_conversation_message_render(
                conversation.get(),
                candidate.second,
                &candidate_rendered)) {
            ai_core_warn(
                "LiteRT-LM conversation render failed schema=" +
                candidate.first + " reason=" + candidate_rendered
            );
            render_error = candidate_rendered;
            continue;
        }
        message_json = candidate.second;
        selected_schema = candidate.first;
        rendered = candidate_rendered;
        break;
    }

    if (message_json.empty()) {
        result.error = render_error.empty()
            ? "LiteRT-LM conversation message render failed."
            : render_error;
        return result;
    }

    ai_core_info(
        "LiteRT-LM conversation render ok schema=" + selected_schema +
        " path_present=" +
        (selected_schema == "official_path" ? "true" : "false") +
        " blob_fallback=" +
        (selected_schema == "official_blob" ? "true" : "false") +
        " rendered_chars=" + std::to_string(rendered.size())
    );

    const auto blocking_started_at = std::chrono::steady_clock::now();
    JsonResponsePtr blocking_response(
        litert_lm_conversation_send_message(
            conversation.get(),
            message_json.c_str(),
            nullptr
        ),
        litert_lm_json_response_delete
    );
    if (blocking_response) {
        const char* raw_response_ptr =
            litert_lm_json_response_get_string(blocking_response.get());
        const std::string raw_response =
            raw_response_ptr == nullptr ? std::string() : raw_response_ptr;
        std::string extracted_text;
        std::string extraction_error;
        if (try_extract_text_from_conversation_response_string(
                raw_response,
                &extracted_text,
                &extraction_error)) {
            const auto blocking_finished_at = std::chrono::steady_clock::now();
            const int elapsed_ms = static_cast<int>(std::chrono::duration_cast<
                std::chrono::milliseconds>(
                    blocking_finished_at - blocking_started_at
                ).count());
            result.metrics = benchmark_metrics_from_conversation(
                conversation.get(),
                elapsed_ms
            );
            result.success = true;
            result.text = extracted_text;
            ai_core_info(
                "LiteRT-LM conversation blocking probe ok schema=" +
                selected_schema +
                " response_chars=" + std::to_string(extracted_text.size())
            );
            return result;
        }
        ai_core_warn(
            "LiteRT-LM conversation blocking probe unusable schema=" +
            selected_schema + " reason=" + extraction_error +
            " raw_chars=" + std::to_string(raw_response.size())
        );
    } else {
        ai_core_warn(
            "LiteRT-LM conversation blocking probe returned null schema=" +
            selected_schema
        );
    }

    StreamCollectState state;
    const auto started_at = std::chrono::steady_clock::now();
    ActiveConversationScope active_scope(conversation.get());
    ai_core_info(
        "LiteRT-LM conversation multimodal chat start image_count=" +
        std::to_string(images.size()) +
        " message_json_chars=" + std::to_string(message_json.size()) +
        " rendered_chars=" + std::to_string(rendered.size())
    );
    const int start_result = litert_lm_conversation_send_message_stream(
        conversation.get(),
        message_json.c_str(),
        nullptr,
        &stream_collect_callback,
        &state
    );
    if (start_result != 0) {
        result.error =
            "LiteRT-LM conversation stream failed to start with code " +
            std::to_string(start_result) + ".";
        return result;
    }

    {
        std::unique_lock<std::mutex> lock(state.mutex);
        const bool completed = state.condition.wait_for(
            lock,
            std::chrono::milliseconds(
                stream_timeout_ms_for_runtime_profile(runtime_profile, 90000)
            ),
            [&state]() { return state.done; }
        );
        if (!completed) {
            result.error = "LiteRT-LM conversation stream timed out.";
            return result;
        }
    }

    const auto finished_at = std::chrono::steady_clock::now();
    const int elapsed_ms = static_cast<int>(std::chrono::duration_cast<
        std::chrono::milliseconds>(finished_at - started_at).count());
    result.metrics = benchmark_metrics_from_conversation(
        conversation.get(),
        elapsed_ms
    );

    if (state.text.empty()) {
        result.error = state.error.empty()
            ? "LiteRT-LM conversation stream produced no response."
            : state.error;
        return result;
    }

    result.success = true;
    result.text = state.text;
    return result;
}

GenerationResult run_generation(
    LiteRtLmEngine* engine,
    const std::string& prompt_text,
    int max_output_tokens,
    const LiteRtLmSamplerParams& sampler_params,
    const std::string& runtime_profile
) {
    GenerationResult result;
    if (engine == nullptr) {
        result.error = "LiteRT-LM engine is not initialized.";
        return result;
    }

    SessionConfigPtr config =
        create_text_session_config(max_output_tokens, sampler_params);
    if (!config) {
        result.error = "Failed to create LiteRT-LM session config.";
        return result;
    }

    const std::vector<LiteRtLmImageInput> no_images;
    const std::vector<LiteRtLmInputData> input_data_entries =
        build_input_data_entries(prompt_text, no_images);

    bool use_stream_fallback = false;
    std::string fallback_reason;

    {
        SessionPtr session(
            litert_lm_engine_create_session(engine, config.get()),
            litert_lm_session_delete
        );
        if (!session) {
            result.error = "Failed to create LiteRT-LM session.";
            return result;
        }

        const auto started_at = std::chrono::steady_clock::now();
        ActiveSessionScope active_scope(session.get());
        const int prefill_result = litert_lm_session_run_prefill(
            session.get(),
            input_data_entries.data(),
            input_data_entries.size()
        );
        if (prefill_result != 0) {
            result.error = "LiteRT-LM prefill failed with code " +
                std::to_string(prefill_result) + ".";
            use_stream_fallback = true;
            fallback_reason =
                "LiteRT-LM prefill failed. Retrying with stream fallback "
                "after releasing primary session prompt_chars=" +
                std::to_string(prompt_text.size()) +
                " max_output_tokens=" + std::to_string(max_output_tokens) +
                " code=" + std::to_string(prefill_result);
        } else {
            ResponsesPtr responses(
                litert_lm_session_run_decode(session.get()),
                litert_lm_responses_delete
            );
            const auto finished_at = std::chrono::steady_clock::now();

            const int elapsed_ms = static_cast<int>(std::chrono::duration_cast<
                std::chrono::milliseconds>(finished_at - started_at).count());

            if (!responses) {
                result.error = "LiteRT-LM decode returned no response.";
                result.metrics.total_ms = elapsed_ms;
                use_stream_fallback = true;
                fallback_reason =
                    "LiteRT-LM decode returned no response. Retrying with "
                    "stream fallback after releasing primary session "
                    "prompt_chars=" +
                    std::to_string(prompt_text.size()) +
                    " max_output_tokens=" +
                    std::to_string(max_output_tokens);
            } else if (
                litert_lm_responses_get_num_candidates(responses.get()) <= 0
            ) {
                result.error = "LiteRT-LM generation returned zero candidates.";
                result.metrics.total_ms = elapsed_ms;
                return result;
            } else {
                const char* response_text =
                    litert_lm_responses_get_response_text_at(
                        responses.get(),
                        0
                    );
                if (response_text == nullptr) {
                    result.error =
                        "LiteRT-LM generation returned an empty candidate.";
                    result.metrics.total_ms = elapsed_ms;
                    return result;
                }

                result.success = true;
                result.text = response_text;
                result.metrics =
                    benchmark_metrics_from_session(session.get(), elapsed_ms);
                return result;
            }
        }
    }

    if (use_stream_fallback) {
        ai_core_warn(fallback_reason);
        return run_generation_stream_collect(
            engine,
            prompt_text,
            max_output_tokens,
            sampler_params,
            runtime_profile
        );
    }

    return result;
}

GenerationResult run_generation(
    LiteRtLmEngine* engine,
    const std::string& prompt_text,
    const std::vector<LiteRtLmImageInput>& images,
    int max_output_tokens,
    const LiteRtLmSamplerParams& sampler_params,
    const std::string& runtime_profile
) {
    GenerationResult result;
    if (engine == nullptr) {
        result.error = "LiteRT-LM engine is not initialized.";
        return result;
    }

    SessionConfigPtr config =
        create_multimodal_session_config(max_output_tokens, sampler_params);
    if (!config) {
        result.error = "Failed to create LiteRT-LM session config.";
        return result;
    }

    const std::vector<LiteRtLmInputData> input_data_entries =
        build_input_data_entries(prompt_text, images);

    bool use_stream_fallback = false;

    {
        SessionPtr session(
            litert_lm_engine_create_session(engine, config.get()),
            litert_lm_session_delete
        );
        if (!session) {
            result.error = "Failed to create LiteRT-LM session.";
            return result;
        }

        const auto started_at = std::chrono::steady_clock::now();
        ActiveSessionScope active_scope(session.get());
        ResponsesPtr responses(
            litert_lm_session_generate_content(
                session.get(),
                input_data_entries.data(),
                input_data_entries.size()
            ),
            litert_lm_responses_delete
        );
        const auto finished_at = std::chrono::steady_clock::now();

        const int elapsed_ms = static_cast<int>(std::chrono::duration_cast<
            std::chrono::milliseconds>(finished_at - started_at).count());

        if (!responses) {
            result.error =
                "LiteRT-LM multimodal generation returned no response.";
            result.metrics.total_ms = elapsed_ms;
            use_stream_fallback = true;
        } else if (litert_lm_responses_get_num_candidates(responses.get()) <= 0) {
            result.error =
                "LiteRT-LM multimodal generation returned zero candidates.";
            result.metrics.total_ms = elapsed_ms;
            return result;
        } else {
            const char* response_text =
                litert_lm_responses_get_response_text_at(responses.get(), 0);
            if (response_text == nullptr) {
                result.error =
                    "LiteRT-LM multimodal generation returned an empty candidate.";
                result.metrics.total_ms = elapsed_ms;
                return result;
            }

            result.success = true;
            result.text = response_text;
            result.metrics =
                benchmark_metrics_from_session(session.get(), elapsed_ms);
            return result;
        }
    }

    if (use_stream_fallback) {
        ai_core_warn(
            "LiteRT-LM multimodal generate_content returned no response. "
            "Retrying with stream fallback after releasing primary session "
            "prompt_chars=" +
            std::to_string(prompt_text.size()) +
            " image_count=" + std::to_string(images.size()) +
            " max_output_tokens=" + std::to_string(max_output_tokens)
        );
        return run_generation_stream_collect(
            engine,
            prompt_text,
            images,
            max_output_tokens,
            sampler_params,
            runtime_profile
        );
    }

    return result;
}

struct EngineSelection {
    EnginePtr engine;
    std::string executor_backend;
    std::string vision_executor_backend;
    bool vision_enabled;
    std::string failure_reason;
};

EngineSelection create_engine_for_runtime_profile(
    const char* model_path,
    const std::string& runtime_profile,
    int max_num_tokens,
    bool enable_vision
) {
    static std::once_flag once;
    std::call_once(once, []() { litert_lm_set_min_log_level(2); });

    std::string combined_failure_reason;
    for (const char* executor_backend :
         ordered_executor_backends_for_profile(runtime_profile)) {
        if (!enable_vision) {
            for (const auto& attempt :
                 engine_create_attempts_for_text_profile(runtime_profile)) {
                EngineSettingsPtr settings = create_engine_settings(
                    model_path,
                    executor_backend,
                    nullptr,
                    max_num_tokens,
                    attempt.force_max_num_tokens,
                    attempt.parallel_file_section_loading
                );
                if (!settings) {
                    if (!combined_failure_reason.empty()) {
                        combined_failure_reason += " ";
                    }
                    combined_failure_reason +=
                        std::string("Settings creation failed file=") +
                        basename_from_path(model_path) +
                        " text=" + executor_backend +
                        " vision=none" +
                        " runtime_profile=" + runtime_profile +
                        " attempt=" + attempt.label +
                        " force_max_tokens=" +
                        (attempt.force_max_num_tokens ? "true" : "false") +
                        " parallel=" +
                        (attempt.parallel_file_section_loading ? "true"
                                                               : "false") +
                        " max_tokens=" + std::to_string(max_num_tokens) + ".";
                    continue;
                }

                EnginePtr engine(
                    litert_lm_engine_create(settings.get()),
                    litert_lm_engine_delete
                );
                if (engine) {
                    ai_core_info(
                        "LiteRT-LM engine config file=" +
                        basename_from_path(model_path) +
                        " text_backend=" + std::string(executor_backend) +
                        " vision_backend=none" +
                        " runtime_profile=" + runtime_profile +
                        " engine_attempt=" + attempt.label +
                        " force_max_tokens=" +
                        std::string(
                            attempt.force_max_num_tokens ? "true" : "false"
                        ) +
                        " parallel_file_section_loading=" +
                        std::string(
                            attempt.parallel_file_section_loading ? "true"
                                                                  : "false"
                        ) +
                        " max_tokens=" + std::to_string(max_num_tokens)
                    );
                    return EngineSelection{
                        std::move(engine),
                        executor_backend,
                        std::string(),
                        false,
                        std::string(),
                    };
                }

                if (!combined_failure_reason.empty()) {
                    combined_failure_reason += " ";
                }
                combined_failure_reason +=
                    std::string("Engine creation failed file=") +
                    basename_from_path(model_path) +
                    " text=" + executor_backend +
                    " vision=none" +
                    " runtime_profile=" + runtime_profile +
                    " attempt=" + attempt.label +
                    " force_max_tokens=" +
                    (attempt.force_max_num_tokens ? "true" : "false") +
                    " parallel=" +
                    (attempt.parallel_file_section_loading ? "true" : "false") +
                    " max_tokens=" + std::to_string(max_num_tokens) + ".";
            }
            continue;
        }

        for (const auto& vision_executor_backend :
             ordered_vision_backends_for_profile(
                 runtime_profile,
                 executor_backend
             )) {
            EngineSettingsPtr settings = create_engine_settings(
                model_path,
                executor_backend,
                vision_executor_backend.c_str(),
                max_num_tokens,
                true,
                true
            );
            if (!settings) {
                if (!combined_failure_reason.empty()) {
                    combined_failure_reason += " ";
                }
                combined_failure_reason +=
                    std::string("Settings creation failed for text=") +
                    executor_backend + " vision=" + vision_executor_backend +
                    ".";
                continue;
            }

            EnginePtr engine(
                litert_lm_engine_create(settings.get()),
                litert_lm_engine_delete
            );
            if (engine) {
                ai_core_info(
                    "LiteRT-LM engine config file=" +
                    basename_from_path(model_path) +
                    " text_backend=" + std::string(executor_backend) +
                    " vision_backend=" + vision_executor_backend +
                    " runtime_profile=" + runtime_profile
                );
                return EngineSelection{
                    std::move(engine),
                    executor_backend,
                    vision_executor_backend,
                    true,
                    std::string(),
                };
            }

            if (!combined_failure_reason.empty()) {
                combined_failure_reason += " ";
            }
            combined_failure_reason +=
                std::string("Engine creation failed for text=") +
                executor_backend + " vision=" + vision_executor_backend + ".";
        }
    }

    return EngineSelection{
        EnginePtr(nullptr, litert_lm_engine_delete),
        std::string(),
        std::string(),
        false,
        combined_failure_reason.empty()
            ? "LiteRT-LM could not initialize CPU or GPU runtime."
            : combined_failure_reason,
    };
}

#endif  // MINDFLOW_ENABLE_LITERT_LM

}  // namespace

class LiteRtLmAdapter {
public:
    bool load_model(
        const char* model_path,
        const char* backend_type,
        const char* runtime_profile,
        bool enable_vision = false
    ) {
#if defined(MINDFLOW_ENABLE_LITERT_LM) && MINDFLOW_ENABLE_LITERT_LM
        if (!ensure_litert_api_loaded(&last_error_)) {
            return false;
        }
        if (!is_litert_lm_backend(backend_type)) {
            last_error_ = "LiteRT-LM adapter only supports android_litert_lm.";
            return false;
        }

        const std::string path = model_path != nullptr ? model_path : "";
        if (!file_exists(path)) {
            last_error_ = "LiteRT-LM model file was not found.";
            return false;
        }

        const std::string profile =
            runtime_profile != nullptr ? runtime_profile : "standard";
        const int context_tokens =
            default_context_tokens_for_model(path, profile);
        EngineSelection selection =
            create_engine_for_runtime_profile(
                model_path,
                profile,
                context_tokens,
                enable_vision
            );
        if (!selection.engine) {
            last_error_ = selection.failure_reason;
            return false;
        }

        unload_model();
        engine_ = selection.engine.release();
        loaded_model_path_ = path;
        loaded_model_basename_ = basename_from_path(path);
        loaded_backend_type_ = backend_type != nullptr ? backend_type : "";
        loaded_runtime_profile_ = profile;
        loaded_executor_backend_ = selection.executor_backend;
        loaded_vision_executor_backend_ = selection.vision_executor_backend;
        loaded_requires_vision_ = selection.vision_enabled;
        loaded_context_tokens_ = context_tokens;
        loaded_model_size_mb_ = model_size_mb(model_path);
        last_error_.clear();
        ai_core_info(
            "LiteRT-LM load_model ok file=" + loaded_model_basename_ +
            " executor=" + loaded_executor_backend_ +
            " vision_executor=" +
                (loaded_vision_executor_backend_.empty()
                    ? std::string("none")
                    : loaded_vision_executor_backend_) +
            " profile=" + loaded_runtime_profile_ +
            " context_tokens=" + std::to_string(loaded_context_tokens_)
        );
        return true;
#else
        (void)model_path;
        (void)backend_type;
        (void)runtime_profile;
        last_error_ = kLiteRtLmUnavailableReason;
        return false;
#endif
    }

    bool set_runtime_profile(const char* runtime_profile) {
#if defined(MINDFLOW_ENABLE_LITERT_LM) && MINDFLOW_ENABLE_LITERT_LM
        if (!ensure_litert_api_loaded(&last_error_)) {
            return false;
        }
        const std::string profile =
            runtime_profile != nullptr ? runtime_profile : "standard";
        if (engine_ == nullptr) {
            loaded_runtime_profile_ = profile;
            last_error_ = "LiteRT-LM engine is not initialized.";
            return false;
        }

        loaded_runtime_profile_ = profile;
        const auto desired_backends =
            ordered_executor_backends_for_profile(profile);
        if (!desired_backends.empty() &&
            loaded_executor_backend_ == desired_backends.front()) {
            last_error_.clear();
            return true;
        }

        const int context_tokens = loaded_context_tokens_ > 0
            ? loaded_context_tokens_
            : default_context_tokens_for_model(loaded_model_path_, profile);
        EngineSelection selection = create_engine_for_runtime_profile(
            loaded_model_path_.c_str(),
            profile,
            context_tokens,
            loaded_requires_vision_
        );
        if (!selection.engine) {
            last_error_ = selection.failure_reason;
            return false;
        }

        if (engine_ != nullptr) {
            litert_lm_engine_delete(engine_);
        }
        engine_ = selection.engine.release();
        loaded_executor_backend_ = selection.executor_backend;
        loaded_vision_executor_backend_ = selection.vision_executor_backend;
        loaded_requires_vision_ = selection.vision_enabled;
        loaded_context_tokens_ = context_tokens;
        last_error_.clear();
        return true;
#else
        (void)runtime_profile;
        last_error_ = kLiteRtLmUnavailableReason;
        return false;
#endif
    }

    void unload_model() {
#if defined(MINDFLOW_ENABLE_LITERT_LM) && MINDFLOW_ENABLE_LITERT_LM
        if (engine_ != nullptr) {
            litert_lm_engine_delete(engine_);
            engine_ = nullptr;
        }
        loaded_model_path_.clear();
        loaded_model_basename_.clear();
        loaded_backend_type_.clear();
        loaded_runtime_profile_.clear();
        loaded_executor_backend_.clear();
        loaded_vision_executor_backend_.clear();
        loaded_requires_vision_ = false;
        loaded_context_tokens_ = 0;
        loaded_model_size_mb_ = 0.0;
#endif
        last_error_.clear();
    }

    std::string infer_note(const std::string& input_text) {
#if defined(MINDFLOW_ENABLE_LITERT_LM) && MINDFLOW_ENABLE_LITERT_LM
        if (engine_ == nullptr) {
            last_error_ = "LiteRT-LM engine is not initialized.";
            return "{\"error\":\"Engine not initialized\"}";
        }

        const std::string operation_mode =
            note_operation_mode_from_payload(input_text);
        const std::string prompt =
            build_note_prompt(input_text, operation_mode);
        const int max_output_tokens =
            note_max_gen_for_operation(operation_mode);
        const int context_tokens = loaded_context_tokens_ > 0
            ? loaded_context_tokens_
            : default_context_tokens_for_model(
                loaded_model_path_,
                loaded_runtime_profile_
            );
        if (prompt_likely_exceeds_context(
                prompt,
                max_output_tokens,
                context_tokens
            )) {
            last_error_ =
                "LiteRT-LM note prompt is too large for current context window.";
            ai_core_warn(
                "LiteRT-LM infer_note aborted file=" + loaded_model_basename_ +
                " executor=" + loaded_executor_backend_ +
                " operation=" + operation_mode +
                " prompt_chars=" + std::to_string(prompt.size()) +
                " context_tokens=" + std::to_string(context_tokens)
            );
            return std::string("{\"error\":\"") +
                escape_json(last_error_) +
                "\"}";
        }
        const LiteRtLmSamplerParams primary_sampler =
            sampler_for_note_operation(
                operation_mode,
                loaded_executor_backend_
            );
        const bool wants_low_impact_thread =
            is_note_operation_mode(operation_mode) &&
            runtime_profile_requests_low_impact_thread(loaded_runtime_profile_);
        ScopedLowImpactThreadPriority low_impact_thread_scope(
            wants_low_impact_thread
        );
        ai_core_info(
            "LiteRT-LM note session_create_start file=" +
            loaded_model_basename_ +
            " executor=" + loaded_executor_backend_ +
            " operation=" + operation_mode +
            " sampler=" + sampler_kind_label(primary_sampler) +
            " low_impact_thread_requested=" +
                std::string(
                    low_impact_thread_scope.requested() ? "true" : "false"
                ) +
            " low_impact_thread_applied=" +
                std::string(
                    low_impact_thread_scope.applied() ? "true" : "false"
                ) +
            " prompt_chars=" + std::to_string(prompt.size()) +
            " max_output_tokens=" + std::to_string(max_output_tokens)
        );
        GenerationResult result = run_generation(
            engine_,
            prompt,
            max_output_tokens,
            primary_sampler,
            loaded_runtime_profile_
        );
        if (!result.success &&
            operation_mode == "refine_only_note" &&
            loaded_executor_backend_ == "cpu" &&
            result.error == "Failed to create LiteRT-LM session." &&
            !is_conservative_refine_sampler(primary_sampler)) {
            ai_core_warn(
                "LiteRT-LM note session_create_failed file=" +
                loaded_model_basename_ +
                " executor=" + loaded_executor_backend_ +
                " operation=" + operation_mode +
                " sampler=" + sampler_kind_label(primary_sampler) +
                " error=" + result.error
            );
            ai_core_warn(
                "LiteRT-LM note session_create_retry file=" +
                loaded_model_basename_ +
                " executor=" + loaded_executor_backend_ +
                " operation=" + operation_mode +
                " sampler=conservative_refine" +
                " prompt_chars=" + std::to_string(prompt.size()) +
                " max_output_tokens=" + std::to_string(max_output_tokens)
            );
            result = run_generation(
                engine_,
                prompt,
                max_output_tokens,
                conservative_refine_note_sampler(),
                loaded_runtime_profile_
            );
        }
        if (!result.success) {
            last_error_ = result.error;
            ai_core_warn(
                "LiteRT-LM infer_note failed file=" + loaded_model_basename_ +
                " executor=" + loaded_executor_backend_ +
                " operation=" + operation_mode +
                " error=" + last_error_
            );
            return std::string("{\"error\":\"") +
                escape_json(last_error_) +
                "\"}";
        }

        last_error_.clear();
        ai_core_info(
            "LiteRT-LM infer_note ok file=" + loaded_model_basename_ +
            " executor=" + loaded_executor_backend_ +
            " operation=" + operation_mode +
            " sampler=" + sampler_kind_label(primary_sampler) +
            " response_chars=" + std::to_string(result.text.size()) +
            " total_ms=" + std::to_string(result.metrics.total_ms) +
            " prompt_ms=" + std::to_string(result.metrics.prompt_ms) +
            " first_token_ms=" + std::to_string(result.metrics.first_token_ms) +
            " decode_ms_per_token=" +
                std::to_string(result.metrics.decode_ms_per_token) +
            " generated_tokens=" +
                std::to_string(result.metrics.generated_tokens)
        );
        return ensure_note_json_prefix(result.text);
#else
        (void)input_text;
        last_error_ = kLiteRtLmUnavailableReason;
        return unavailable_error_json();
#endif
    }

    std::string infer_note_with_images(
        const std::string& input_text,
        const std::vector<LiteRtLmImageInput>& images
    ) {
#if defined(MINDFLOW_ENABLE_LITERT_LM) && MINDFLOW_ENABLE_LITERT_LM
        if (!ensure_loaded_model_for_request(
                loaded_model_path_.c_str(),
                loaded_backend_type_.c_str(),
                loaded_runtime_profile_.c_str(),
                true
            )) {
            return std::string("{\"error\":\"") +
                escape_json(last_error_) +
                "\"}";
        }
        if (engine_ == nullptr) {
            last_error_ = "LiteRT-LM engine is not initialized.";
            return "{\"error\":\"Engine not initialized\"}";
        }

        const std::string operation_mode =
            note_operation_mode_from_payload(input_text);
        ParsedMultimodalChatPayload payload;
        payload.system_prompt =
            note_system_prompt_body_for_operation(operation_mode);
        payload.user_text = build_note_conversation_user_text(input_text);
        const int max_output_tokens =
            note_max_gen_for_operation(operation_mode);
        const LiteRtLmSamplerParams primary_sampler =
            sampler_for_note_operation(
                operation_mode,
                loaded_executor_backend_
            );
        ai_core_info(
            "LiteRT-LM multimodal note request start file=" +
            loaded_model_basename_ +
            " text_backend=" + loaded_executor_backend_ +
            " vision_backend=" + loaded_vision_executor_backend_ +
            " route=conversation_api prompt_template=enabled"
            " operation=" + operation_mode +
            " image_count=" + std::to_string(images.size()) +
            " prompt_chars=" + std::to_string(payload.user_text.size())
        );
        GenerationResult result =
            run_conversation_multimodal_chat_stream_collect(
            engine_,
            payload,
            images,
            max_output_tokens,
            primary_sampler,
            loaded_runtime_profile_
        );
        if (!result.success) {
            last_error_ = result.error;
            return std::string("{\"error\":\"") +
                escape_json(last_error_) +
                "\"}";
        }

        last_error_.clear();
        return ensure_note_json_prefix(result.text);
#else
        (void)input_text;
        (void)images;
        last_error_ = kLiteRtLmUnavailableReason;
        return unavailable_error_json();
#endif
    }

    std::string infer_chat(const std::string& prompt_text) {
#if defined(MINDFLOW_ENABLE_LITERT_LM) && MINDFLOW_ENABLE_LITERT_LM
        if (engine_ == nullptr) {
            last_error_ = "LiteRT-LM engine is not initialized.";
            return "{\"error\":\"Engine not initialized\"}";
        }

        const std::string built_prompt =
            build_chat_prompt(prompt_text, loaded_model_basename_);
        GenerationResult result = run_generation(
            engine_,
            built_prompt,
            chat_max_output_tokens_for_model(loaded_model_basename_),
            sampler_for_chat_model(loaded_model_basename_),
            loaded_runtime_profile_
        );
        if (!result.success) {
            last_error_ = result.error;
            ai_core_warn(
                "LiteRT-LM infer_chat failed file=" + loaded_model_basename_ +
                " executor=" + loaded_executor_backend_ +
                " error=" + last_error_
            );
            return std::string("{\"error\":\"") +
                escape_json(last_error_) +
                "\"}";
        }

        last_error_.clear();
        ai_core_info(
            "LiteRT-LM infer_chat ok file=" + loaded_model_basename_ +
            " executor=" + loaded_executor_backend_ +
            " response_chars=" + std::to_string(result.text.size())
        );
        return sanitize_chat_response(
            loaded_model_basename_,
            prompt_text,
            result.text
        );
#else
        (void)prompt_text;
        last_error_ = kLiteRtLmUnavailableReason;
        return unavailable_error_json();
#endif
    }

    std::string infer_chat_with_images(
        const std::string& prompt_text,
        const std::vector<LiteRtLmImageInput>& images
    ) {
#if defined(MINDFLOW_ENABLE_LITERT_LM) && MINDFLOW_ENABLE_LITERT_LM
        if (!ensure_loaded_model_for_request(
                loaded_model_path_.c_str(),
                loaded_backend_type_.c_str(),
                loaded_runtime_profile_.c_str(),
                true
            )) {
            return std::string("{\"error\":\"") +
                escape_json(last_error_) +
                "\"}";
        }
        if (engine_ == nullptr) {
            last_error_ = "LiteRT-LM engine is not initialized.";
            return "{\"error\":\"Engine not initialized\"}";
        }

        const ParsedMultimodalChatPayload payload =
            parse_multimodal_chat_payload_or_fallback(
                prompt_text,
                loaded_model_basename_
            );
        const std::string user_text = build_multimodal_user_text(payload);
        ai_core_info(
            "LiteRT-LM multimodal chat request start file=" +
            loaded_model_basename_ +
            " text_backend=" + loaded_executor_backend_ +
            " vision_backend=" + loaded_vision_executor_backend_ +
            " route=conversation_api prompt_template=enabled" +
            " image_count=" + std::to_string(images.size()) +
            " prompt_chars=" + std::to_string(prompt_text.size()) +
            " user_text_chars=" + std::to_string(user_text.size())
        );
        GenerationResult result =
            run_conversation_multimodal_chat_stream_collect(
            engine_,
            payload,
            images,
            chat_max_output_tokens_for_model(loaded_model_basename_),
            sampler_for_chat_model(loaded_model_basename_),
            loaded_runtime_profile_
        );
        if (!result.success) {
            last_error_ = result.error;
            ai_core_warn(
                "LiteRT-LM infer_chat_with_images failed file=" +
                loaded_model_basename_ +
                " executor=" + loaded_executor_backend_ +
                " error=" + last_error_
            );
            return std::string("{\"error\":\"") +
                escape_json(last_error_) +
                "\"}";
        }

        last_error_.clear();
        return sanitize_chat_response(
            loaded_model_basename_,
            prompt_text,
            result.text
        );
#else
        (void)prompt_text;
        (void)images;
        last_error_ = kLiteRtLmUnavailableReason;
        return unavailable_error_json();
#endif
    }

    std::string infer_chat_stream(
        const std::string& prompt_text,
        const std::function<void(const std::string&)>& on_chunk
    ) {
#if defined(MINDFLOW_ENABLE_LITERT_LM) && MINDFLOW_ENABLE_LITERT_LM
        if (engine_ == nullptr) {
            last_error_ = "LiteRT-LM engine is not initialized.";
            return "{\"error\":\"Engine not initialized\"}";
        }
        const std::string built_prompt =
            build_chat_prompt(prompt_text, loaded_model_basename_);
        int forwarded_chunk_count = 0;
        int first_forwarded_chunk_ms = -1;
        GenerationResult result = run_generation_stream_forward(
            engine_,
            built_prompt,
            chat_max_output_tokens_for_model(loaded_model_basename_),
            sampler_for_chat_model(loaded_model_basename_),
            loaded_runtime_profile_,
            on_chunk,
            &forwarded_chunk_count,
            &first_forwarded_chunk_ms
        );
        if (!result.success) {
            last_error_ = result.error;
            ai_core_warn(
                "LiteRT-LM infer_chat_stream failed file=" +
                loaded_model_basename_ +
                " executor=" + loaded_executor_backend_ +
                " error=" + last_error_
            );
            return std::string("{\"error\":\"") +
                escape_json(last_error_) +
                "\"}";
        }

        last_error_.clear();
        ai_core_info(
            "LiteRT-LM infer_chat_stream ok file=" +
            loaded_model_basename_ +
            " executor=" + loaded_executor_backend_ +
            " forwarded_chunks=" + std::to_string(forwarded_chunk_count) +
            " first_chunk_ms=" + std::to_string(first_forwarded_chunk_ms) +
            " response_chars=" + std::to_string(result.text.size())
        );
        return sanitize_chat_response(
            loaded_model_basename_,
            prompt_text,
            result.text
        );
#else
        (void)prompt_text;
        (void)on_chunk;
        last_error_ = kLiteRtLmUnavailableReason;
        return unavailable_error_json();
#endif
    }

    std::string infer_chat_stream_with_images(
        const std::string& prompt_text,
        const std::vector<LiteRtLmImageInput>& images,
        const std::function<void(const std::string&)>& on_chunk
    ) {
#if defined(MINDFLOW_ENABLE_LITERT_LM) && MINDFLOW_ENABLE_LITERT_LM
        const std::string result =
            infer_chat_with_images(prompt_text, images);
        if (last_error_.empty() && on_chunk) {
            on_chunk(result);
        }
        return result;
#else
        (void)prompt_text;
        (void)images;
        (void)on_chunk;
        last_error_ = kLiteRtLmUnavailableReason;
        return unavailable_error_json();
#endif
    }

    std::string probe_backend(const char* model_path, const char* backend_type) {
#if defined(MINDFLOW_ENABLE_LITERT_LM) && MINDFLOW_ENABLE_LITERT_LM
        const std::string backend =
            backend_type != nullptr ? backend_type : kLiteRtLmBackendType;
        const double memory_mb = model_size_mb(model_path);
        const std::string basename =
            basename_from_path(model_path != nullptr ? model_path : "");

        ai_core_info(
            "LiteRT-LM probe_backend start file=" + basename +
            " backend=" + backend
        );

        if (!is_litert_lm_backend(backend_type)) {
            last_error_ = "LiteRT-LM adapter only supports android_litert_lm.";
            return std::string("{\"available\":false,\"compatible\":false,\"backend\":\"") +
                escape_json(backend) +
                "\",\"reason\":\"" +
                escape_json(last_error_) +
                "\",\"memoryMb\":0,\"deviceMemoryMb\":0,\"deviceMemoryFreeMb\":0,\"deviceCount\":0,\"deviceNames\":[],\"deviceDescriptions\":[],\"deviceRegistries\":[]}";
        }

        if (memory_mb <= 0.0) {
            last_error_ = "LiteRT-LM model file was not found.";
            return std::string("{\"available\":false,\"compatible\":false,\"backend\":\"") +
                escape_json(backend) +
                "\",\"reason\":\"" +
                escape_json(last_error_) +
                "\",\"memoryMb\":0,\"deviceMemoryMb\":0,\"deviceMemoryFreeMb\":0,\"deviceCount\":0,\"deviceNames\":[],\"deviceDescriptions\":[],\"deviceRegistries\":[]}";
        }

        if (!ensure_loaded_model_for_request(
            model_path,
            backend_type,
            loaded_runtime_profile_.empty()
                ? "standard"
                : loaded_runtime_profile_.c_str()
        )) {
            return std::string("{\"available\":false,\"compatible\":false,\"backend\":\"") +
                escape_json(backend) +
                "\",\"reason\":\"" +
                escape_json(last_error_) +
                "\",\"memoryMb\":" +
                std::to_string(memory_mb) +
                ",\"deviceMemoryMb\":0,\"deviceMemoryFreeMb\":0,\"deviceCount\":0,\"deviceNames\":[],\"deviceDescriptions\":[],\"deviceRegistries\":[]}";
        }

        last_error_.clear();
        ai_core_info(
            "LiteRT-LM probe_backend ok file=" + basename +
            " executor=" + loaded_executor_backend_
        );
        return std::string("{\"available\":true,\"compatible\":true,\"backend\":\"") +
            escape_json(backend) +
            "\",\"selectedRuntimeBackend\":\"" +
            escape_json(loaded_executor_backend_) +
            "\",\"reason\":\"LiteRT-LM runtime is available.\",\"memoryMb\":" +
            std::to_string(memory_mb) +
            ",\"deviceMemoryMb\":0,\"deviceMemoryFreeMb\":0,\"deviceCount\":1,\"deviceNames\":[\"" +
            escape_json(loaded_executor_backend_) +
            "\"],\"deviceDescriptions\":[\"LiteRT-LM " +
            escape_json(loaded_executor_backend_) +
            " executor\"],\"deviceRegistries\":[\"litert_lm\"]}";
#else
        (void)model_path;
        last_error_ = kLiteRtLmUnavailableReason;
        const std::string backend =
            backend_type != nullptr ? backend_type : "android_litert_lm";
        return std::string("{\"available\":false,\"compatible\":false,\"backend\":\"") +
               escape_json(backend) +
               "\",\"reason\":\"" +
               escape_json(last_error_) +
               "\"}";
#endif
    }

    std::string benchmark_backend(
        const char* model_path,
        const char* backend_type,
            const char* prompt_text,
            const char* operation_mode,
            int max_gen_tokens
    ) {
#if defined(MINDFLOW_ENABLE_LITERT_LM) && MINDFLOW_ENABLE_LITERT_LM
        if (!ensure_litert_api_loaded(&last_error_)) {
            return std::string("{\"success\":false,\"error\":\"") +
                escape_json(last_error_) +
                "\"}";
        }
        const std::string basename =
            basename_from_path(model_path != nullptr ? model_path : "");
        if (!is_litert_lm_backend(backend_type)) {
            last_error_ = "LiteRT-LM adapter only supports android_litert_lm.";
            return std::string("{\"success\":false,\"error\":\"") +
                escape_json(last_error_) +
                "\"}";
        }

        if (model_size_mb(model_path) <= 0.0) {
            last_error_ = "LiteRT-LM model file was not found.";
            return std::string("{\"success\":false,\"error\":\"") +
                escape_json(last_error_) +
                "\"}";
        }

        const std::string operation =
            operation_mode != nullptr ? operation_mode : "chat";
        const std::string input =
            prompt_text != nullptr ? prompt_text : std::string();
        const std::string prompt = operation == "chat"
            ? build_chat_prompt(input, loaded_model_basename_)
            : build_note_prompt(input, operation);

        ai_core_info(
            "LiteRT-LM benchmark_backend start file=" + basename +
            " operation=" + operation +
            " prompt_chars=" + std::to_string(prompt.size()) +
            " max_gen_tokens=" + std::to_string(max_gen_tokens)
        );

        if (!ensure_loaded_model_for_request(
            model_path,
            backend_type,
            loaded_runtime_profile_.empty()
                ? "standard"
                : loaded_runtime_profile_.c_str()
        )) {
            return std::string("{\"success\":false,\"error\":\"") +
                escape_json(last_error_) +
                "\"}";
        }

        const LiteRtLmSamplerParams sampler = operation == "chat"
            ? sampler_for_chat_model(loaded_model_basename_)
            : sampler_for_note_operation(operation, loaded_executor_backend_);
        GenerationResult result = run_generation(
            engine_,
            prompt,
            max_gen_tokens,
            sampler,
            loaded_runtime_profile_
        );
        if (!result.success) {
            last_error_ = result.error;
            ai_core_warn("LiteRT-LM benchmark failed: " + last_error_);
            return std::string("{\"success\":false,\"error\":\"") +
                escape_json(last_error_) +
                "\"}";
        }

        last_error_.clear();
        std::ostringstream buffer;
        buffer << "{\"success\":true"
               << ",\"promptMs\":" << result.metrics.prompt_ms
               << ",\"firstTokenMs\":" << result.metrics.first_token_ms
               << ",\"decodeMsPerToken\":" << result.metrics.decode_ms_per_token
               << ",\"generatedTokens\":" << result.metrics.generated_tokens
               << ",\"totalMs\":" << result.metrics.total_ms
               << ",\"memoryMb\":" << model_size_mb(model_path)
               << ",\"inputChars\":" << input.size()
               << ",\"promptChars\":" << prompt.size()
               << ",\"operationMode\":\"" << escape_json(operation) << "\""
               << ",\"selectedRuntimeBackend\":\""
               << escape_json(loaded_executor_backend_) << "\""
               << "}";
        ai_core_info(
            "LiteRT-LM benchmark_backend ok file=" + basename +
            " executor=" + loaded_executor_backend_ +
            " total_ms=" + std::to_string(result.metrics.total_ms)
        );
        return buffer.str();
#else
        (void)model_path;
        (void)backend_type;
        (void)prompt_text;
        (void)operation_mode;
        (void)max_gen_tokens;
        last_error_ = kLiteRtLmUnavailableReason;
        return std::string("{\"success\":false,\"error\":\"") +
               escape_json(last_error_) +
               "\"}";
#endif
    }

    const char* last_error_c_str() const {
        return last_error_.empty() ? nullptr : last_error_.c_str();
    }

    static void request_global_cancel() {
#if defined(MINDFLOW_ENABLE_LITERT_LM) && MINDFLOW_ENABLE_LITERT_LM
        std::string ignored;
        if (!ensure_litert_api_loaded(&ignored)) {
            return;
        }
        std::lock_guard<std::mutex> lock(g_active_session_mutex);
        if (g_active_session != nullptr) {
            litert_lm_session_cancel_process(g_active_session);
        }
        if (g_active_conversation != nullptr) {
            litert_lm_conversation_cancel_process(g_active_conversation);
        }
#endif
    }

private:
    bool ensure_loaded_model_for_request(
        const char* model_path,
        const char* backend_type,
        const char* runtime_profile,
        bool requires_vision = false
    ) {
#if defined(MINDFLOW_ENABLE_LITERT_LM) && MINDFLOW_ENABLE_LITERT_LM
        const std::string path = model_path != nullptr ? model_path : "";
        const std::string backend = backend_type != nullptr ? backend_type : "";
        const std::string profile =
            runtime_profile != nullptr ? runtime_profile : "standard";
        if (engine_ != nullptr &&
            path == loaded_model_path_ &&
            backend == loaded_backend_type_ &&
            profile == loaded_runtime_profile_ &&
            (!requires_vision || loaded_requires_vision_)) {
            return true;
        }
        return load_model(
            model_path,
            backend_type,
            runtime_profile,
            requires_vision
        );
#else
        (void)model_path;
        (void)backend_type;
        (void)runtime_profile;
        (void)requires_vision;
        last_error_ = kLiteRtLmUnavailableReason;
        return false;
#endif
    }

#if defined(MINDFLOW_ENABLE_LITERT_LM) && MINDFLOW_ENABLE_LITERT_LM
    LiteRtLmEngine* engine_ = nullptr;
    std::string loaded_model_path_;
    std::string loaded_model_basename_;
    std::string loaded_backend_type_;
    std::string loaded_runtime_profile_;
    std::string loaded_executor_backend_;
    std::string loaded_vision_executor_backend_;
    bool loaded_requires_vision_ = false;
    int loaded_context_tokens_ = 0;
    double loaded_model_size_mb_ = 0.0;
#endif
    std::string last_error_;
};

bool litert_lm_runtime_available(std::string* unavailable_reason) {
#if defined(MINDFLOW_ENABLE_LITERT_LM) && MINDFLOW_ENABLE_LITERT_LM
    std::string resolved_error;
    const bool available = ensure_litert_api_loaded(&resolved_error);
    if (unavailable_reason != nullptr) {
        *unavailable_reason = available ? std::string() : resolved_error;
    }
    return available;
#else
    if (unavailable_reason != nullptr) {
        *unavailable_reason = kLiteRtLmUnavailableReason;
    }
    return false;
#endif
}

const char* litert_lm_runtime_unavailable_reason() {
    static std::string reason;
    const bool available = litert_lm_runtime_available(&reason);
    if (available) {
        reason.clear();
    }
    return reason.c_str();
}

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

std::string litert_lm_adapter_infer_note_with_images(
    LiteRtLmAdapter* adapter,
    const std::string& input_text,
    const std::vector<LiteRtLmImageInput>& images
) {
    return adapter == nullptr
        ? unavailable_error_json()
        : adapter->infer_note_with_images(input_text, images);
}

std::string litert_lm_adapter_infer_chat(
    LiteRtLmAdapter* adapter,
    const std::string& prompt_text
) {
    return adapter == nullptr
        ? unavailable_error_json()
        : adapter->infer_chat(prompt_text);
}

std::string litert_lm_adapter_infer_chat_with_images(
    LiteRtLmAdapter* adapter,
    const std::string& prompt_text,
    const std::vector<LiteRtLmImageInput>& images
) {
    return adapter == nullptr
        ? unavailable_error_json()
        : adapter->infer_chat_with_images(prompt_text, images);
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

std::string litert_lm_adapter_infer_chat_stream_with_images(
    LiteRtLmAdapter* adapter,
    const std::string& prompt_text,
    const std::vector<LiteRtLmImageInput>& images,
    const std::function<void(const std::string&)>& on_chunk
) {
    return adapter == nullptr
        ? unavailable_error_json()
        : adapter->infer_chat_stream_with_images(
              prompt_text,
              images,
              on_chunk
          );
}

std::string litert_lm_adapter_probe_backend(
    LiteRtLmAdapter* adapter,
    const char* model_path,
    const char* backend_type
) {
    const char* unavailable_reason = litert_lm_runtime_unavailable_reason();
    return adapter == nullptr
        ? std::string("{\"available\":false,\"compatible\":false,\"reason\":\"") +
              escape_json(unavailable_reason != nullptr &&
                                  unavailable_reason[0] != '\0'
                              ? unavailable_reason
                              : kLiteRtLmUnavailableReason) +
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
    const char* unavailable_reason = litert_lm_runtime_unavailable_reason();
    return adapter == nullptr
        ? std::string("{\"success\":false,\"error\":\"") +
              escape_json(unavailable_reason != nullptr &&
                                  unavailable_reason[0] != '\0'
                              ? unavailable_reason
                              : kLiteRtLmUnavailableReason) +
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
    if (adapter != nullptr) {
        return adapter->last_error_c_str();
    }
    const char* unavailable_reason = litert_lm_runtime_unavailable_reason();
    return unavailable_reason != nullptr && unavailable_reason[0] != '\0'
        ? unavailable_reason
        : kLiteRtLmUnavailableReason;
}

void litert_lm_adapter_request_global_cancel() {
    LiteRtLmAdapter::request_global_cancel();
}

}  // namespace ai_core
