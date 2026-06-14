cmake_minimum_required(VERSION 3.10)

project(mindflow_ai LANGUAGES CXX C)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(MINDFLOW_NATIVE_BUILD_STAMP "local-dev-native" CACHE STRING "Native runtime build stamp")
set(MINDFLOW_RUNTIME_COMPATIBILITY_VERSION "phase8-gemma-v4" CACHE STRING "Native runtime compatibility version")
set(MINDFLOW_VENDORED_LITERT_LM_TAG "unknown" CACHE STRING "Vendored LiteRT-LM tag packaged into this native build")
option(MINDFLOW_ENABLE_LITERT_LM "Enable LiteRT-LM native runtime packaging hooks" OFF)
set(MINDFLOW_LITERT_LM_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/third_party/litert_lm" CACHE PATH "Path to the vendored LiteRT-LM package root")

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
set(MINDFLOW_LLAMA_CPP_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/third_party/llama.cpp")

if(NOT EXISTS "${MINDFLOW_LLAMA_CPP_ROOT}/CMakeLists.txt")
    message(FATAL_ERROR
        "The llama.cpp submodule is not initialized at ${MINDFLOW_LLAMA_CPP_ROOT}. "
        "Run `git submodule update --init --recursive native/ai_core/third_party/llama.cpp` "
        "from the MindFlow repo root before rebuilding native code."
    )
endif()

add_subdirectory(third_party/llama.cpp EXCLUDE_FROM_ALL)

# Define the shared library that Flutter will load
add_library(mindflow_ai SHARED
    src/ai_api.cpp
    src/engine/llama_adapter.cpp
    src/engine/litert_lm_adapter.cpp
    src/engine/mindflow_ai_engine.cpp
    src/platform/native_library_loader.cpp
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

if(MINDFLOW_ENABLE_LITERT_LM)
    target_include_directories(mindflow_ai PRIVATE
        "${MINDFLOW_LITERT_LM_ROOT}"
        "${MINDFLOW_LITERT_LM_ROOT}/include"
        "${MINDFLOW_LITERT_LM_ROOT}/c"
    )

    if(ANDROID AND NOT ANDROID_ABI STREQUAL "arm64-v8a")
        message(FATAL_ERROR "LiteRT-LM packaging is currently limited to Android arm64-v8a.")
    endif()

    if(ANDROID)
        set(MINDFLOW_LITERT_LM_ANDROID_PREBUILT_DIR
            "${MINDFLOW_LITERT_LM_ROOT}/prebuilt/android/${ANDROID_ABI}"
        )
        set(MINDFLOW_LITERT_LM_C_API_LIB
            "${MINDFLOW_LITERT_LM_ANDROID_PREBUILT_DIR}/liblitert_lm_c_api.so"
        )
        set(MINDFLOW_ANDROID_STL_SHARED_LIB
            "${CMAKE_ANDROID_NDK}/toolchains/llvm/prebuilt/windows-x86_64/sysroot/usr/lib/aarch64-linux-android/libc++_shared.so"
        )

        if(NOT EXISTS "${MINDFLOW_LITERT_LM_C_API_LIB}")
            message(FATAL_ERROR "LiteRT-LM C API library was not found at ${MINDFLOW_LITERT_LM_C_API_LIB}")
        endif()
        if(NOT EXISTS "${MINDFLOW_ANDROID_STL_SHARED_LIB}")
            message(FATAL_ERROR "Android libc++ shared runtime was not found at ${MINDFLOW_ANDROID_STL_SHARED_LIB}")
        endif()

        add_custom_target(mindflow_android_stl_runtime ALL
            COMMAND ${CMAKE_COMMAND} -E copy_if_different
                "${MINDFLOW_ANDROID_STL_SHARED_LIB}"
                "$<TARGET_FILE_DIR:mindflow_ai>/libc++_shared.so"
            DEPENDS mindflow_ai
            VERBATIM
        )
    endif()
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
    MINDFLOW_VENDORED_LITERT_LM_TAG="${MINDFLOW_VENDORED_LITERT_LM_TAG}"
    MINDFLOW_ENABLE_LITERT_LM=$<IF:$<BOOL:${MINDFLOW_ENABLE_LITERT_LM}>,1,0>
)

if(NOT ANDROID)
    add_executable(mindflow_ai_native_smoke_test
        test_main.cpp
        src/ai_api.cpp
        src/engine/llama_adapter.cpp
        src/engine/litert_lm_adapter.cpp
        src/engine/mindflow_ai_engine.cpp
        src/platform/native_library_loader.cpp
    )

    target_include_directories(mindflow_ai_native_smoke_test PRIVATE
        include
        third_party/llama.cpp/include
        third_party/llama.cpp/ggml/include
        third_party/llama.cpp/common
        third_party/llama.cpp/vendor
    )

    target_link_libraries(mindflow_ai_native_smoke_test PRIVATE llama common)

    if(MINDFLOW_ENABLE_LITERT_LM)
        target_include_directories(mindflow_ai_native_smoke_test PRIVATE
            "${MINDFLOW_LITERT_LM_ROOT}"
            "${MINDFLOW_LITERT_LM_ROOT}/include"
            "${MINDFLOW_LITERT_LM_ROOT}/c"
        )
    endif()

    target_compile_definitions(mindflow_ai_native_smoke_test PRIVATE
        MINDFLOW_NATIVE_BUILD_STAMP="${MINDFLOW_NATIVE_BUILD_STAMP}"
        MINDFLOW_RUNTIME_COMPATIBILITY_VERSION="${MINDFLOW_RUNTIME_COMPATIBILITY_VERSION}"
        MINDFLOW_VENDORED_LITERT_LM_TAG="${MINDFLOW_VENDORED_LITERT_LM_TAG}"
        MINDFLOW_ENABLE_LITERT_LM=$<IF:$<BOOL:${MINDFLOW_ENABLE_LITERT_LM}>,1,0>
        MINDFLOW_ANDROID_VULKAN_BF16_SHADERS_ENABLED=0
    )

    add_executable(windows_abi_smoke_test
        tools/windows_abi_smoke_test.cpp
    )
    target_include_directories(windows_abi_smoke_test PRIVATE include)
    target_compile_definitions(windows_abi_smoke_test PRIVATE
        MINDFLOW_ENABLE_LITERT_LM=$<IF:$<BOOL:${MINDFLOW_ENABLE_LITERT_LM}>,1,0>
    )

    if(MINDFLOW_ENABLE_LITERT_LM)
        add_executable(mindflow_ai_windows_prompt_runner
            tools/windows_prompt_runner.cpp
        )
        target_include_directories(mindflow_ai_windows_prompt_runner PRIVATE include)
        target_compile_definitions(mindflow_ai_windows_prompt_runner PRIVATE
            MINDFLOW_ENABLE_LITERT_LM=1
        )
    endif()
endif()
