cmake_minimum_required(VERSION 3.10)

project(mindflow_ai LANGUAGES CXX C)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(MINDFLOW_NATIVE_BUILD_STAMP "local-dev-native" CACHE STRING "Native runtime build stamp")
set(MINDFLOW_RUNTIME_COMPATIBILITY_VERSION "phase8-gemma-v4" CACHE STRING "Native runtime compatibility version")

# Optimization flags for Gemma on Android
if(ANDROID_ABI STREQUAL "arm64-v8a")
    set(GGML_CPU_AARCH64 ON CACHE BOOL "ARM64 SIMD" FORCE)
else()
    set(GGML_CPU_AARCH64 OFF CACHE BOOL "Disable ARM64 SIMD on non-ARM ABIs" FORCE)
endif()
set(GGML_OPENMP OFF CACHE BOOL "Disable OpenMP for mobile" FORCE)
if(ANDROID AND ANDROID_ABI STREQUAL "arm64-v8a")
    set(GGML_VULKAN ON CACHE BOOL "Enable Vulkan backend on Android ARM64 builds" FORCE)
else()
    set(GGML_VULKAN OFF CACHE BOOL "Disable Vulkan backend outside Android ARM64 builds" FORCE)
endif()

if(ANDROID AND ANDROID_ABI STREQUAL "arm64-v8a" AND DEFINED HEXAGON_SDK_ROOT AND DEFINED HEXAGON_TOOLS_ROOT)
    set(GGML_HEXAGON ON CACHE BOOL "Enable Hexagon backend when the SDK is available on Android ARM64 builds" FORCE)
else()
    set(GGML_HEXAGON OFF CACHE BOOL "Disable Hexagon backend when the SDK is unavailable or the ABI is not Android ARM64" FORCE)
endif()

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

if(DEFINED Vulkan_INCLUDE_DIR AND EXISTS "${Vulkan_INCLUDE_DIR}")
    target_include_directories(mindflow_ai PRIVATE "${Vulkan_INCLUDE_DIR}")
endif()

if(ANDROID AND MINDFLOW_ANDROID_VULKAN_BF16_SHADERS_ENABLED)
    target_compile_definitions(mindflow_ai PRIVATE MINDFLOW_ANDROID_VULKAN_BF16_SHADERS_ENABLED=1)
else()
    target_compile_definitions(mindflow_ai PRIVATE MINDFLOW_ANDROID_VULKAN_BF16_SHADERS_ENABLED=0)
endif()

# Link llama.cpp
if(ANDROID)
    target_link_libraries(mindflow_ai PRIVATE llama common log)
else()
    target_link_libraries(mindflow_ai PRIVATE llama common)
endif()

target_compile_definitions(mindflow_ai PRIVATE
    MINDFLOW_NATIVE_BUILD_STAMP="${MINDFLOW_NATIVE_BUILD_STAMP}"
    MINDFLOW_RUNTIME_COMPATIBILITY_VERSION="${MINDFLOW_RUNTIME_COMPATIBILITY_VERSION}"
)
