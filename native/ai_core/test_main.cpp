#include "include/ai_api.h"
#include <iostream>

int main() {
    ai_handle_t handle = nullptr;
    if (ai_init(&handle) != 0) {
        std::cerr << "Init failed\n";
        return 1;
    }
    std::cout << "Init OK\n";
    if (ai_load_model(handle, "d:\\NoteAppProject\\assets\\models\\tinyllama.gguf") != 0) {
        std::cerr << "Load failed\n";
        return 1;
    }
    std::cout << "Load OK\n";
    char* result = nullptr;
    if (ai_process_note(handle, "Hello", &result) == 0 && result) {
        std::cout << "Result: " << result << "\n";
        ai_free_string(result);
    }
    ai_shutdown(handle);
    return 0;
}
