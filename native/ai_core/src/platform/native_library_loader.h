#pragma once

#include <string>

namespace ai_core {

using NativeLibraryHandle = void*;

bool open_native_library(
    const std::string& library_name,
    NativeLibraryHandle* out_handle,
    std::string* error
);

bool resolve_native_library_symbol(
    NativeLibraryHandle handle,
    const char* symbol_name,
    void** target,
    std::string* error
);

void close_native_library(NativeLibraryHandle handle);

}  // namespace ai_core
