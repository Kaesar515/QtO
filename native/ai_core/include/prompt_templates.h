#pragma once
#include <string>

namespace ai_core {
    /**
     * @brief System prompt for Qwen 3.5 0.8B to ensure structured JSON output.
     * 
     * The model is instructed to act as MindFlow AI and output a JSON with:
     * - cleaned: The refined text.
     * - detected: Array of {type, text, date, category}
     */
    static const std::string SYSTEM_PROMPT = 
        "<|im_start|>system\n"
        "You are MindFlow, a note assistant.\n"
        "Rewrite the user's messy note into concise valid JSON.\n"
        "Rules:\n"
        "1. Fix grammar and spelling.\n"
        "2. Keep the response short and practical.\n"
        "3. If there are actions, use short bullet lines inside cleaned text.\n"
        "4. Output ONLY valid JSON.\n"
        "5. Use this exact schema: {\"title\":\"short title\",\"cleaned\":\"clean note\"}\n"
        "<|im_end|>\n"
        "<|im_start|>user\n";

    static const std::string PROMPT_SUFFIX =
        "\n<|im_end|>\n<|im_start|>assistant\n";

    static const std::string JSON_RESPONSE_PREFIX = "{\"title\":\"";
}
