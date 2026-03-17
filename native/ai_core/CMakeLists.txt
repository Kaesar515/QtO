cmake_minimum_required(VERSION 3.10)

project(mindflow_ai LANGUAGES CXX C)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# Optimization flags for Qwen on Android
if(ANDROID_ABI STREQUAL "arm64-v8a")
    set(GGML_CPU_AARCH64 ON CACHE BOOL "ARM64 SIMD" FORCE)
else()
    set(GGML_CPU_AARCH64 OFF CACHE BOOL "Disable ARM64 SIMD on non-ARM ABIs" FORCE)
endif()
set(GGML_OPENMP OFF CACHE BOOL "Disable OpenMP for mobile" FORCE)

# Setup llama.cpp
set(LLAMA_BUILD_COMMON ON CACHE BOOL "Build common utils library" FORCE)
set(LLAMA_BUILD_EXAMPLES OFF CACHE BOOL "Build examples" FORCE)
set(LLAMA_BUILD_SERVER OFF CACHE BOOL "Build server example" FORCE)
set(LLAMA_BUILD_TESTS OFF CACHE BOOL "Build tests" FORCE)

add_subdirectory(third_party/llama.cpp EXCLUDE_FROM_ALL)

# Define the shared library that Flutter will load
add_library(mindflow_ai SHARED
    src/ai_api.cpp
    src/engine/llama_adapter.cpp
)

# Include directories
target_include_directories(mindflow_ai PUBLIC
    include
    third_party/llama.cpp/include
    third_party/llama.cpp/ggml/include
    third_party/llama.cpp/common
    third_party/llama.cpp/vendor
)

# Link llama.cpp
if(ANDROID)
    target_link_libraries(mindflow_ai PRIVATE llama common log)
else()
    target_link_libraries(mindflow_ai PRIVATE llama common)
endif()
