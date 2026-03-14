project(mind_flow_native)

cmake_minimum_required(VERSION 3.10)

# Set C++ standard
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# AI Core shared library
add_library(ai_core SHARED
    ai_bridge.cpp
    # Add llama.cpp sources here later
)

# Include directories
target_include_directories(ai_core PUBLIC
    .
    # Add llama.cpp include dirs here later
)

# Output directory for the shared library
set_target_properties(ai_core PROPERTIES
    LIBRARY_OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}"
)
