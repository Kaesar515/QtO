#include "../include/ai_api.h"

#include <windows.h>

#include <iostream>
#include <string>

namespace {

bool contains(const std::string& haystack, const std::string& needle) {
    return haystack.find(needle) != std::string::npos;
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

std::wstring utf8_to_utf16(const std::string& value) {
    if (value.empty()) {
        return std::wstring();
    }

    const int wide_length = MultiByteToWideChar(
        CP_UTF8,
        0,
        value.c_str(),
        -1,
        nullptr,
        0
    );
    if (wide_length <= 0) {
        return std::wstring();
    }

    std::wstring wide(static_cast<size_t>(wide_length), L'\0');
    MultiByteToWideChar(
        CP_UTF8,
        0,
        value.c_str(),
        -1,
        wide.data(),
        wide_length
    );
    if (!wide.empty() && wide.back() == L'\0') {
        wide.pop_back();
    }
    return wide;
}

std::wstring current_module_directory() {
    std::wstring buffer(MAX_PATH, L'\0');
    DWORD length = GetModuleFileNameW(nullptr, buffer.data(), static_cast<DWORD>(buffer.size()));
    while (length >= buffer.size()) {
        buffer.resize(buffer.size() * 2, L'\0');
        length = GetModuleFileNameW(nullptr, buffer.data(), static_cast<DWORD>(buffer.size()));
    }
    buffer.resize(length);

    const size_t separator = buffer.find_last_of(L"\\/");
    if (separator == std::wstring::npos) {
        return std::wstring();
    }
    return buffer.substr(0, separator);
}

std::wstring runtime_directory_from_args(int argc, char** argv) {
    if (argc >= 2 && argv[1] != nullptr && argv[1][0] != '\0') {
        return utf8_to_utf16(argv[1]);
    }
    return current_module_directory();
}

int fail(HMODULE module, ai_handle_t handle, const std::string& message) {
    std::cerr << message << "\n";
    if (handle != nullptr) {
        auto shutdown_fn = reinterpret_cast<decltype(&ai_shutdown)>(
            GetProcAddress(module, "ai_shutdown")
        );
        if (shutdown_fn != nullptr) {
            shutdown_fn(handle);
        }
    }
    if (module != nullptr) {
        FreeLibrary(module);
    }
    return 1;
}

template <typename FunctionType>
bool resolve_symbol(
    HMODULE module,
    const char* symbol_name,
    FunctionType* out
) {
    const FARPROC symbol = GetProcAddress(module, symbol_name);
    if (symbol == nullptr) {
        return false;
    }
    *out = reinterpret_cast<FunctionType>(symbol);
    return true;
}

}  // namespace

int main(int argc, char** argv) {
    const std::wstring runtime_directory = runtime_directory_from_args(argc, argv);
    if (runtime_directory.empty()) {
        std::cerr << "Failed to resolve runtime directory.\n";
        return 1;
    }

    if (!SetDefaultDllDirectories(
            LOAD_LIBRARY_SEARCH_DEFAULT_DIRS | LOAD_LIBRARY_SEARCH_USER_DIRS
        )) {
        std::cerr << "SetDefaultDllDirectories failed: "
                  << format_windows_error(GetLastError()) << "\n";
        return 1;
    }

    DLL_DIRECTORY_COOKIE directory_cookie = AddDllDirectory(runtime_directory.c_str());
    if (directory_cookie == 0) {
        std::cerr << "AddDllDirectory failed: "
                  << format_windows_error(GetLastError()) << "\n";
        return 1;
    }

    const std::wstring library_path = runtime_directory + L"\\mindflow_ai.dll";
    HMODULE module = LoadLibraryExW(
        library_path.c_str(),
        nullptr,
        LOAD_LIBRARY_SEARCH_DEFAULT_DIRS |
            LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR |
            LOAD_LIBRARY_SEARCH_USER_DIRS
    );
    if (module == nullptr) {
        RemoveDllDirectory(directory_cookie);
        std::cerr << "Failed to load mindflow_ai.dll: "
                  << format_windows_error(GetLastError()) << "\n";
        return 1;
    }

    auto init_fn = static_cast<decltype(&ai_init)>(nullptr);
    auto shutdown_fn = static_cast<decltype(&ai_shutdown)>(nullptr);
    auto runtime_info_fn = static_cast<decltype(&ai_runtime_info)>(nullptr);
    auto probe_backend_fn = static_cast<decltype(&ai_probe_backend)>(nullptr);
    auto benchmark_backend_fn = static_cast<decltype(&ai_benchmark_backend)>(nullptr);
    auto free_string_fn = static_cast<decltype(&ai_free_string)>(nullptr);
    auto last_error_fn = static_cast<decltype(&ai_last_error)>(nullptr);

    if (!resolve_symbol(module, "ai_init", &init_fn) ||
        !resolve_symbol(module, "ai_shutdown", &shutdown_fn) ||
        !resolve_symbol(module, "ai_runtime_info", &runtime_info_fn) ||
        !resolve_symbol(module, "ai_probe_backend", &probe_backend_fn) ||
        !resolve_symbol(module, "ai_benchmark_backend", &benchmark_backend_fn) ||
        !resolve_symbol(module, "ai_free_string", &free_string_fn) ||
        !resolve_symbol(module, "ai_last_error", &last_error_fn)) {
        const int result = fail(module, nullptr, "Failed to resolve required AI C ABI symbols.");
        RemoveDllDirectory(directory_cookie);
        return result;
    }

    ai_handle_t handle = nullptr;
    if (init_fn(&handle) != 0 || handle == nullptr) {
        const int result = fail(module, nullptr, "ai_init failed.");
        RemoveDllDirectory(directory_cookie);
        return result;
    }

    const char* runtime_info = runtime_info_fn();
    if (runtime_info == nullptr) {
        const int result = fail(module, handle, "Runtime info should not be null.");
        RemoveDllDirectory(directory_cookie);
        return result;
    }

    const std::string runtime_info_payload(runtime_info);
    if (!contains(runtime_info_payload, "\"supportsLiteRtLmRuntime\":")) {
        const int result = fail(module, handle, "Runtime info should expose LiteRT capability.");
        RemoveDllDirectory(directory_cookie);
        return result;
    }

    char* probe_json = nullptr;
    if (probe_backend_fn(
            handle,
            "C:\\fake\\gemma-4-E2B-it.litertlm",
            "android_litert_lm",
            &probe_json
        ) != 0 || probe_json == nullptr) {
        const int result = fail(module, handle, "LiteRT-LM probe call failed.");
        RemoveDllDirectory(directory_cookie);
        return result;
    }

    const std::string probe_payload(probe_json);
    free_string_fn(probe_json);
    if (!contains(probe_payload, "\"available\":false")) {
        const int result = fail(module, handle, "LiteRT-LM probe should report available=false.");
        RemoveDllDirectory(directory_cookie);
        return result;
    }
    if (!contains(probe_payload, "\"compatible\":false")) {
        const int result = fail(module, handle, "LiteRT-LM probe should report compatible=false.");
        RemoveDllDirectory(directory_cookie);
        return result;
    }
    if (!contains(probe_payload, "\"reason\":\"")) {
        const int result = fail(module, handle, "LiteRT-LM probe should include a concrete reason.");
        RemoveDllDirectory(directory_cookie);
        return result;
    }

    char* benchmark_json = nullptr;
    if (benchmark_backend_fn(
            handle,
            "C:\\fake\\gemma-4-E2B-it.litertlm",
            "android_litert_lm",
            "standard",
            "{}",
            "chat",
            32,
            &benchmark_json
        ) != 0 || benchmark_json == nullptr) {
        const int result = fail(module, handle, "LiteRT-LM benchmark call failed.");
        RemoveDllDirectory(directory_cookie);
        return result;
    }

    const std::string benchmark_payload(benchmark_json);
    free_string_fn(benchmark_json);
    if (!contains(benchmark_payload, "\"success\":false")) {
        const int result = fail(module, handle, "LiteRT-LM benchmark should report success=false.");
        RemoveDllDirectory(directory_cookie);
        return result;
    }
    if (!contains(benchmark_payload, "\"error\":\"")) {
        const int result = fail(module, handle, "LiteRT-LM benchmark should include a concrete error.");
        RemoveDllDirectory(directory_cookie);
        return result;
    }

    const char* last_error = last_error_fn(handle);
    if (last_error == nullptr || std::string(last_error).empty()) {
        const int result = fail(module, handle, "LiteRT-LM benchmark should surface a last_error.");
        RemoveDllDirectory(directory_cookie);
        return result;
    }

    shutdown_fn(handle);
    FreeLibrary(module);
    RemoveDllDirectory(directory_cookie);
    std::cout << "Windows ABI smoke test passed\n";
    return 0;
}
