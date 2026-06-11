#include "native_library_loader.h"

#include <string>

#if defined(_WIN32)
#include <windows.h>

namespace {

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

    std::wstring message(buffer, length);
    LocalFree(buffer);
    while (!message.empty() &&
           (message.back() == L'\r' || message.back() == L'\n')) {
        message.pop_back();
    }

    std::string utf8;
    utf8.reserve(message.size());
    for (const wchar_t ch : message) {
        utf8.push_back(static_cast<char>(ch));
    }
    return utf8;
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

bool is_absolute_windows_path(const std::wstring& value) {
    return value.size() >= 2 && value[1] == L':' ||
        (value.size() >= 2 && value[0] == L'\\' && value[1] == L'\\');
}

std::wstring current_module_directory() {
    HMODULE module = nullptr;
    if (!GetModuleHandleExW(
            GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS |
                GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
            reinterpret_cast<LPCWSTR>(&ai_core::open_native_library),
            &module
        )) {
        return std::wstring();
    }

    std::wstring buffer(MAX_PATH, L'\0');
    DWORD length = GetModuleFileNameW(module, buffer.data(), static_cast<DWORD>(buffer.size()));
    while (length >= buffer.size()) {
        buffer.resize(buffer.size() * 2, L'\0');
        length = GetModuleFileNameW(module, buffer.data(), static_cast<DWORD>(buffer.size()));
    }
    buffer.resize(length);

    const size_t separator = buffer.find_last_of(L"\\/");
    if (separator == std::wstring::npos) {
        return std::wstring();
    }
    return buffer.substr(0, separator);
}

std::wstring resolve_library_path(const std::string& library_name) {
    const std::wstring requested = utf8_to_utf16(library_name);
    if (requested.empty()) {
        return std::wstring();
    }
    if (is_absolute_windows_path(requested)) {
        return requested;
    }
    const std::wstring module_dir = current_module_directory();
    if (module_dir.empty()) {
        return requested;
    }
    return module_dir + L'\\' + requested;
}

}  // namespace

namespace ai_core {

bool open_native_library(
    const std::string& library_name,
    NativeLibraryHandle* out_handle,
    std::string* error
) {
    if (out_handle == nullptr) {
        return false;
    }

    const std::wstring resolved_path = resolve_library_path(library_name);
    if (resolved_path.empty()) {
        if (error != nullptr) {
            *error = "Failed to resolve native library path for " + library_name;
        }
        return false;
    }

    HMODULE module = LoadLibraryExW(
        resolved_path.c_str(),
        nullptr,
        LOAD_LIBRARY_SEARCH_DEFAULT_DIRS | LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR
    );
    if (module == nullptr) {
        if (error != nullptr) {
            *error = "Failed to load native library " + library_name + ": " +
                format_windows_error(GetLastError());
        }
        return false;
    }

    *out_handle = module;
    if (error != nullptr) {
        error->clear();
    }
    return true;
}

bool resolve_native_library_symbol(
    NativeLibraryHandle handle,
    const char* symbol_name,
    void** target,
    std::string* error
) {
    if (handle == nullptr || symbol_name == nullptr || target == nullptr) {
        if (error != nullptr) {
            *error = "Native library symbol resolution received invalid arguments.";
        }
        return false;
    }

    *target = reinterpret_cast<void*>(
        GetProcAddress(static_cast<HMODULE>(handle), symbol_name)
    );
    if (*target == nullptr) {
        if (error != nullptr) {
            *error = std::string("Failed to resolve native symbol ") +
                symbol_name + ": " + format_windows_error(GetLastError());
        }
        return false;
    }

    if (error != nullptr) {
        error->clear();
    }
    return true;
}

void close_native_library(NativeLibraryHandle handle) {
    if (handle != nullptr) {
        FreeLibrary(static_cast<HMODULE>(handle));
    }
}

}  // namespace ai_core

#else

#include <dlfcn.h>

namespace ai_core {

bool open_native_library(
    const std::string& library_name,
    NativeLibraryHandle* out_handle,
    std::string* error
) {
    if (out_handle == nullptr) {
        return false;
    }

    dlerror();
    void* handle = dlopen(library_name.c_str(), RTLD_NOW | RTLD_GLOBAL);
    if (handle == nullptr) {
        if (error != nullptr) {
            const char* loader_error = dlerror();
            *error = std::string("Failed to load native library ") +
                library_name + ": " +
                (loader_error != nullptr ? loader_error : "unknown loader error");
        }
        return false;
    }

    *out_handle = handle;
    if (error != nullptr) {
        error->clear();
    }
    return true;
}

bool resolve_native_library_symbol(
    NativeLibraryHandle handle,
    const char* symbol_name,
    void** target,
    std::string* error
) {
    dlerror();
    *target = dlsym(handle, symbol_name);
    const char* resolved_error = dlerror();
    if (resolved_error != nullptr || *target == nullptr) {
        if (error != nullptr) {
            *error = std::string("Failed to resolve native symbol ") +
                symbol_name + ": " +
                (resolved_error != nullptr ? resolved_error : "unknown error");
        }
        return false;
    }

    if (error != nullptr) {
        error->clear();
    }
    return true;
}

void close_native_library(NativeLibraryHandle handle) {
    if (handle != nullptr) {
        dlclose(handle);
    }
}

}  // namespace ai_core

#endif
