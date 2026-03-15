cmake_minimum_required(VERSION 3.10)
project(ai_core LANGUAGES CXX C)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# Define the shared library
add_library(ai_core SHARED
    src/ai_api.cpp
    src/engine/llama_adapter.cpp
)

# Include directories
target_include_directories(ai_core PUBLIC
    include
    ${CMAKE_CURRENT_SOURCE_ERROR}/third_party/llama.cpp
)

# Future: Link llama.cpp here
# target_link_libraries(ai_core PRIVATE llama)
