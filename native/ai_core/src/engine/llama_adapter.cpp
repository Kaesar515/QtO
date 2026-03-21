#include "../../third_party/llama.cpp/include/llama.h"
#include "../../third_party/llama.cpp/common/common.h"
#include "../../include/prompt_templates.h"
#include <algorithm>
#include <string>
#include <thread>
#include <vector>
#include <iostream>

namespace ai_core {

class LlamaAdapter {
public:
    LlamaAdapter() : model(nullptr), ctx(nullptr) {
        llama_backend_init();
    }

    ~LlamaAdapter() {
        if (ctx) llama_free(ctx);
        if (model) llama_model_free(model);
        llama_backend_free();
    }

    bool load_model(const char* model_path) {
        last_error.clear();

        llama_model_params mparams = llama_model_default_params();
        mparams.use_mmap = false; 
        
        model = llama_model_load_from_file(model_path, mparams);
        if (!model) {
            last_error = "llama_model_load_from_file failed";
            return false;
        }

        llama_context_params cparams = llama_context_default_params();
        const int thread_count = std::max(1u, std::min(4u, std::thread::hardware_concurrency()));
        cparams.n_ctx = 1536;
        cparams.n_batch = 128;
        cparams.n_ubatch = 128;
        cparams.n_threads = thread_count;
        cparams.n_threads_batch = thread_count;
        
        ctx = llama_init_from_model(model, cparams);
        if (!ctx) {
            last_error = "llama_init_from_model failed";
            return false;
        }

        return true;
    }

    std::string infer(const std::string& input_text) {
        if (!ctx || !model) {
            last_error = "Engine not initialized";
            return "{\"error\": \"Engine not initialized\"}";
        }

        last_error.clear();

        const struct llama_vocab* vocab = llama_model_get_vocab(model);
        std::string prompt = SYSTEM_PROMPT + input_text + PROMPT_SUFFIX + JSON_RESPONSE_PREFIX;
        
        // Tokenize
        std::vector<llama_token> tokens(prompt.size() + 2);
        int n_tokens = llama_tokenize(vocab, prompt.c_str(), prompt.size(), tokens.data(), tokens.size(), true, true);
        if (n_tokens < 0) {
            tokens.resize(-n_tokens);
            n_tokens = llama_tokenize(vocab, prompt.c_str(), prompt.size(), tokens.data(), tokens.size(), true, true);
        }
        if (n_tokens < 0) {
            last_error = "llama_tokenize failed";
            return "{\"error\": \"Failed to tokenize prompt\"}";
        }
        tokens.resize(n_tokens);

        // Limit context
        const uint32_t n_ctx_limit = llama_n_ctx(ctx);
        if (tokens.size() > n_ctx_limit - 4) {
             tokens.erase(tokens.begin(), tokens.begin() + (tokens.size() - (n_ctx_limit - 4)));
        }

        // Each note refinement should start from a clean KV state.
        llama_memory_clear(llama_get_memory(ctx), false);

        fprintf(stderr, "[CORE] Tokens: %zu\n", tokens.size());

        // Decode the prompt in chunks. llama.cpp asserts that a single decode
        // call must not exceed n_batch, so long notes need chunked prompt eval.
        const uint32_t prompt_batch_size = std::max<uint32_t>(1, llama_n_batch(ctx));
        for (size_t offset = 0; offset < tokens.size(); offset += prompt_batch_size) {
            const size_t chunk_size = std::min<size_t>(prompt_batch_size, tokens.size() - offset);
            llama_batch prompt_batch = llama_batch_get_one(tokens.data() + offset, chunk_size);
            if (llama_decode(ctx, prompt_batch) != 0) {
                last_error = "Failed to decode prompt";
                fprintf(stderr, "[CORE] ERR: Decode prompt failed at chunk starting %zu\n", offset);
                return "{\"stage\":\"prompt_decode\",\"error\":\"Failed to decode prompt\"}";
            }
        }

        // Use a light sampler chain so the model does not immediately emit EOG.
        auto sparams = llama_sampler_chain_default_params();
        struct llama_sampler* smpl = llama_sampler_chain_init(sparams);
        llama_sampler_chain_add(smpl, llama_sampler_init_top_k(40));
        llama_sampler_chain_add(smpl, llama_sampler_init_top_p(0.90f, 1));
        llama_sampler_chain_add(smpl, llama_sampler_init_temp(0.70f));
        llama_sampler_chain_add(smpl, llama_sampler_init_dist(1234));
        
        std::string response = JSON_RESPONSE_PREFIX;
        llama_token curr_token = -1;
        int n_gen = 0;
        const int max_gen = 320;
        llama_batch batch = llama_batch_get_one(&curr_token, 1);

        fprintf(stderr, "[CORE] Generating: ");
        while (n_gen < max_gen) {
            curr_token = llama_sampler_sample(smpl, ctx, -1);

            if (llama_vocab_is_eog(vocab, curr_token)) {
                fprintf(stderr, " [EOG]\n");
                break;
            }

            char buf[128];
            int n = llama_token_to_piece(vocab, curr_token, buf, sizeof(buf), 0, true);
            if (n > 0) {
                std::string piece(buf, n);
                response.append(piece);
                fprintf(stderr, "%s", piece.c_str());
            }

            // Prepare next batch with the single sampled token. The helper batch
            // tracks positions inside llama_decode(), so do not write batch.pos.
            batch = llama_batch_get_one(&curr_token, 1);

            if (llama_decode(ctx, batch) != 0) {
                last_error = "Decode generation failed";
                fprintf(stderr, " [ERR]\n");
                break;
            }
            n_gen++;
        }
        fprintf(stderr, "\n[CORE] Done. Length: %zu\n", response.length());

        llama_sampler_free(smpl);

        if (response == JSON_RESPONSE_PREFIX ||
            response.find_first_not_of(" \t\r\n") == std::string::npos) {
            last_error = "Model returned empty response";
            return "{\"stage\":\"generation\",\"error\":\"Model returned empty response\"}";
        }

        return response;
    }

    const char* last_error_c_str() const {
        return last_error.empty() ? nullptr : last_error.c_str();
    }

private:
    struct llama_model* model;
    struct llama_context* ctx;
    std::string last_error;
};

} // namespace ai_core
