#include "../include/ai_api.h"

#include <windows.h>

#include <chrono>
#include <filesystem>
#include <future>
#include <iostream>
#include <optional>
#include <sstream>
#include <string>
#include <string_view>
#include <vector>

namespace {

constexpr const char* kLiteRtBackend = "android_litert_lm";

struct RunnerOptions {
    std::filesystem::path runtime_dir;
    std::filesystem::path model_path;
    std::string prompt;
    int timeout_seconds = 60;
};

std::string json_escape(std::string_view value) {
    std::ostringstream escaped;
    for (const char ch : value) {
        switch (ch) {
            case '\\':
                escaped << "\\\\";
                break;
            case '"':
                escaped << "\\\"";
                break;
            case '\b':
                escaped << "\\b";
                break;
            case '\f':
                escaped << "\\f";
                break;
            case '\n':
                escaped << "\\n";
                break;
            case '\r':
                escaped << "\\r";
                break;
            case '\t':
                escaped << "\\t";
                break;
            default:
                if (static_cast<unsigned char>(ch) < 0x20) {
                    escaped << "\\u"
                            << std::hex
                            << std::uppercase
                            << static_cast<int>(static_cast<unsigned char>(ch))
                            << std::dec
                            << std::nouppercase;
                } else {
                    escaped << ch;
                }
                break;
        }
    }
    return escaped.str();
}

bool is_error_payload(const std::string& value) {
    return value.rfind("{\"error\":\"", 0) == 0;
}

std::string format_windows_error(DWORD error_code) {
    LPWSTR buffer = nullptr;
    const DWORD length = FormatMessageW(
        FORMAT_MESSAGE_ALLOCATE_BUFFER |
            FORMAT_MESSAGE_FROM_SYSTEM |
            FORMAT_MESSAGE_IGNORE_INSERTS,
        nullptr,
        error_code,
        MAKELANGID(LANG_NEUTRAL, SUBLANG_DEFAULT),
        reinterpret_cast<LPWSTR>(&buffer),
        0,
        nullptr
    );
    if (length == 0 || buffer == nullptr) {
        return "Windows error " + std::to_string(error_code);
    }

    std::wstring wide_message(buffer, length);
    LocalFree(buffer);
    while (!wide_message.empty() &&
           (wide_message.back() == L'\r' || wide_message.back() == L'\n')) {
        wide_message.pop_back();
    }

    const int utf8_length = WideCharToMultiByte(
        CP_UTF8,
        0,
        wide_message.c_str(),
        static_cast<int>(wide_message.size()),
        nullptr,
        0,
        nullptr,
        nullptr
    );
    if (utf8_length <= 0) {
        return "Windows error " + std::to_string(error_code);
    }

    std::string utf8_message(static_cast<size_t>(utf8_length), '\0');
    WideCharToMultiByte(
        CP_UTF8,
        0,
        wide_message.c_str(),
        static_cast<int>(wide_message.size()),
        utf8_message.data(),
        utf8_length,
        nullptr,
        nullptr
    );
    return utf8_message;
}

std::string to_utf8(const std::filesystem::path& path) {
    return path.u8string();
}

std::optional<RunnerOptions> parse_args(
    int argc,
    char** argv,
    std::string* error
) {
    RunnerOptions options;
    for (int index = 1; index < argc; ++index) {
        const std::string arg = argv[index] != nullptr ? argv[index] : "";
        auto require_value = [&](const char* name) -> const char* {
            if (index + 1 >= argc || argv[index + 1] == nullptr ||
                argv[index + 1][0] == '\0') {
                *error = std::string("Missing value for ") + name + ".";
                return nullptr;
            }
            ++index;
            return argv[index];
        };

        if (arg == "--runtime_dir") {
            const char* value = require_value("--runtime_dir");
            if (value == nullptr) {
                return std::nullopt;
            }
            options.runtime_dir = std::filesystem::absolute(value);
            continue;
        }
        if (arg == "--model_path") {
            const char* value = require_value("--model_path");
            if (value == nullptr) {
                return std::nullopt;
            }
            options.model_path = std::filesystem::absolute(value);
            continue;
        }
        if (arg == "--prompt") {
            const char* value = require_value("--prompt");
            if (value == nullptr) {
                return std::nullopt;
            }
            options.prompt = value;
            continue;
        }
        if (arg == "--timeout_seconds") {
            const char* value = require_value("--timeout_seconds");
            if (value == nullptr) {
                return std::nullopt;
            }
            try {
                options.timeout_seconds = std::stoi(value);
            } catch (...) {
                *error = "Invalid integer for --timeout_seconds.";
                return std::nullopt;
            }
            continue;
        }

        *error = "Unknown argument: " + arg;
        return std::nullopt;
    }

    if (options.runtime_dir.empty()) {
        *error = "Missing required --runtime_dir.";
        return std::nullopt;
    }
    if (options.model_path.empty()) {
        *error = "Missing required --model_path.";
        return std::nullopt;
    }
    if (options.prompt.empty()) {
        *error = "Missing required --prompt.";
        return std::nullopt;
    }
    if (options.timeout_seconds <= 0) {
        *error = "--timeout_seconds must be greater than zero.";
        return std::nullopt;
    }

    return options;
}

int emit_result(
    bool ok,
    int exit_code,
    long long elapsed_ms,
    const std::string& response_text,
    const std::string& error_text,
    const std::string& runtime_info
) {
    std::cout << "{"
              << "\"ok\":" << (ok ? "true" : "false")
              << ",\"exitCode\":" << exit_code
              << ",\"elapsedMs\":" << elapsed_ms
              << ",\"backend\":\"" << kLiteRtBackend << "\""
              << ",\"responseText\":\"" << json_escape(response_text) << "\""
              << ",\"error\":\"" << json_escape(error_text) << "\""
              << ",\"runtimeInfo\":\"" << json_escape(runtime_info) << "\""
              << "}\n";
    return exit_code;
}

}  // namespace

int main(int argc, char** argv) {
    std::string argument_error;
    const auto options = parse_args(argc, argv, &argument_error);
    if (!options.has_value()) {
        return emit_result(false, 2, 0, "", argument_error, "");
    }

    if (!std::filesystem::is_directory(options->runtime_dir)) {
        return emit_result(
            false,
            2,
            0,
            "",
            "Runtime directory was not found.",
            ""
        );
    }
    if (!std::filesystem::is_regular_file(options->model_path)) {
        return emit_result(
            false,
            2,
            0,
            "",
            "Model path was not found.",
            ""
        );
    }
    if (options->model_path.extension() != ".litertlm") {
        return emit_result(
            false,
            2,
            0,
            "",
            "Model path must point to a .litertlm file.",
            ""
        );
    }

    const auto start = std::chrono::steady_clock::now();

    if (!SetDefaultDllDirectories(
            LOAD_LIBRARY_SEARCH_DEFAULT_DIRS | LOAD_LIBRARY_SEARCH_USER_DIRS
        )) {
        return emit_result(
            false,
            3,
            0,
            "",
            "SetDefaultDllDirectories failed: " +
                format_windows_error(GetLastError()),
            ""
        );
    }

    DLL_DIRECTORY_COOKIE directory_cookie =
        AddDllDirectory(options->runtime_dir.c_str());
    if (directory_cookie == 0) {
        return emit_result(
            false,
            3,
            0,
            "",
            "AddDllDirectory failed: " + format_windows_error(GetLastError()),
            ""
        );
    }

    const std::filesystem::path library_path =
        options->runtime_dir / "mindflow_ai.dll";
    HMODULE module = LoadLibraryExW(
        library_path.c_str(),
        nullptr,
        LOAD_LIBRARY_SEARCH_DEFAULT_DIRS |
            LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR |
            LOAD_LIBRARY_SEARCH_USER_DIRS
    );
    if (module == nullptr) {
        RemoveDllDirectory(directory_cookie);
        return emit_result(
            false,
            3,
            0,
            "",
            "Failed to load mindflow_ai.dll: " +
                format_windows_error(GetLastError()),
            ""
        );
    }

    auto resolve_symbol = [&](const char* symbol_name) -> FARPROC {
        return GetProcAddress(module, symbol_name);
    };

    const auto init_fn =
        reinterpret_cast<decltype(&ai_init)>(resolve_symbol("ai_init"));
    const auto shutdown_fn =
        reinterpret_cast<decltype(&ai_shutdown)>(resolve_symbol("ai_shutdown"));
    const auto load_model_fn = reinterpret_cast<decltype(&ai_load_model_with_backend)>(
        resolve_symbol("ai_load_model_with_backend")
    );
    const auto process_chat_stream_fn =
        reinterpret_cast<decltype(&ai_process_chat_stream)>(
            resolve_symbol("ai_process_chat_stream")
        );
    const auto process_chat_with_images_fn =
        reinterpret_cast<decltype(&ai_process_chat_with_images)>(
            resolve_symbol("ai_process_chat_with_images")
        );
    const auto process_chat_fn = reinterpret_cast<decltype(&ai_process_chat)>(
        resolve_symbol("ai_process_chat")
    );
    const auto cancel_inference_fn = reinterpret_cast<decltype(&ai_cancel_active_inference)>(
        resolve_symbol("ai_cancel_active_inference")
    );
    const auto runtime_info_fn = reinterpret_cast<decltype(&ai_runtime_info)>(
        resolve_symbol("ai_runtime_info")
    );
    const auto free_string_fn =
        reinterpret_cast<decltype(&ai_free_string)>(resolve_symbol("ai_free_string"));
    const auto last_error_fn = reinterpret_cast<decltype(&ai_last_error)>(
        resolve_symbol("ai_last_error")
    );

    if (init_fn == nullptr || shutdown_fn == nullptr ||
        load_model_fn == nullptr || process_chat_fn == nullptr ||
        process_chat_stream_fn == nullptr ||
        process_chat_with_images_fn == nullptr ||
        cancel_inference_fn == nullptr || runtime_info_fn == nullptr ||
        free_string_fn == nullptr || last_error_fn == nullptr) {
        FreeLibrary(module);
        RemoveDllDirectory(directory_cookie);
        return emit_result(
            false,
            3,
            0,
            "",
            "Failed to resolve required AI ABI symbols.",
            ""
        );
    }

    ai_handle_t handle = nullptr;
    std::string runtime_info_payload;
    int exit_code = 0;
    std::string response_text;
    std::string error_text;
    bool initialized = false;

    if (init_fn(&handle) != 0 || handle == nullptr) {
        error_text = "ai_init failed.";
        exit_code = 4;
    } else {
        initialized = true;
        const char* runtime_info = runtime_info_fn();
        if (runtime_info != nullptr) {
            runtime_info_payload = runtime_info;
        }

        if (load_model_fn(
                handle,
                to_utf8(options->model_path).c_str(),
                kLiteRtBackend
            ) != 0) {
            const char* last_error = last_error_fn(handle);
            error_text = last_error != nullptr && last_error[0] != '\0'
                ? last_error
                : "ai_load_model_with_backend failed.";
            exit_code = 5;
        } else {
            auto inference_future = std::async(
                std::launch::async,
                [&, handle]() -> std::pair<int, std::string> {
                    std::string streamed_output;
                    auto on_chunk = [](const char* chunk_text, void* user_data) {
                        if (chunk_text == nullptr || user_data == nullptr) {
                            return;
                        }
                        auto* collected =
                            static_cast<std::string*>(user_data);
                        collected->append(chunk_text);
                    };
                    char* output_text = nullptr;
                    const int result = process_chat_stream_fn(
                        handle,
                        options->prompt.c_str(),
                        on_chunk,
                        &streamed_output,
                        &output_text
                    );
                    std::string output;
                    if (output_text != nullptr) {
                        output = output_text;
                        free_string_fn(output_text);
                    }
                    if (output.empty()) {
                        output = std::move(streamed_output);
                    }
                    if (result == 0 &&
                        (output.empty() || is_error_payload(output))) {
                        char* direct_output = nullptr;
                        const int direct_result = process_chat_fn(
                            handle,
                            options->prompt.c_str(),
                            &direct_output
                        );
                        if (direct_output != nullptr) {
                            output = direct_output;
                            free_string_fn(direct_output);
                        }
                        if (direct_result == 0 &&
                            !output.empty() &&
                            !is_error_payload(output)) {
                            return {0, output};
                        }
                    }
                    return {result, output};
                }
            );

            const auto wait_result = inference_future.wait_for(
                std::chrono::seconds(options->timeout_seconds)
            );
            if (wait_result == std::future_status::timeout) {
                cancel_inference_fn();
                const auto elapsed_ms =
                    std::chrono::duration_cast<std::chrono::milliseconds>(
                        std::chrono::steady_clock::now() - start
                    ).count();
                emit_result(
                    false,
                    6,
                    elapsed_ms,
                    "",
                    "Timed out waiting for model response.",
                    runtime_info_payload
                );
                std::cout.flush();
                std::cerr.flush();
                ExitProcess(6);
            } else {
                const auto [result, output] = inference_future.get();
                response_text = output;
                if (result != 0) {
                    const char* last_error = last_error_fn(handle);
                    error_text = last_error != nullptr && last_error[0] != '\0'
                        ? last_error
                        : "ai_process_chat failed.";
                    exit_code = 7;
                } else if (is_error_payload(response_text)) {
                    error_text = response_text;
                    response_text.clear();
                    exit_code = 7;
                } else if (response_text.empty()) {
                    error_text = "Model response was empty.";
                    exit_code = 8;
                }
            }
        }
    }

    if (initialized) {
        shutdown_fn(handle);
    }
    FreeLibrary(module);
    RemoveDllDirectory(directory_cookie);

    const auto elapsed_ms = std::chrono::duration_cast<std::chrono::milliseconds>(
        std::chrono::steady_clock::now() - start
    ).count();
    return emit_result(
        exit_code == 0,
        exit_code,
        elapsed_ms,
        response_text,
        error_text,
        runtime_info_payload
    );
}
