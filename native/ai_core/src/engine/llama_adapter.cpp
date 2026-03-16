#include "llama.h"
#include "common.h"
#include "prompt_templates.h"
#include <string>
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
        llama_model_params mparams = llama_model_default_params();
        mparams.use_mmap = false; 
        
        model = llama_model_load_from_file(model_path, mparams);
        if (!model) {
            return false;
        }

        llama_context_params cparams = llama_context_default_params();
        cparams.n_ctx = 2048; 
        cparams.n_batch = 512;
        
        ctx = llama_init_from_model(model, cparams);
        if (!ctx) {
            return false;
        }

        return true;
    }

    std::string infer(const std::string& input_text) {
        if (!ctx || !model) {
            return "{\"error\": \"Engine not initialized\"}";
        }

        const struct llama_vocab* vocab = llama_model_get_vocab(model);
        std::string prompt = SYSTEM_PROMPT + input_text + PROMPT_SUFFIX;
        
        // Tokenize
        std::vector<llama_token> tokens(prompt.size() + 2);
        int n_tokens = llama_tokenize(vocab, prompt.c_str(), prompt.size(), tokens.data(), tokens.size(), true, true);
        if (n_tokens < 0) {
            tokens.resize(-n_tokens);
            n_tokens = llama_tokenize(vocab, prompt.c_str(), prompt.size(), tokens.data(), tokens.size(), true, true);
        }
        tokens.resize(n_tokens);
        
        // Limit context
        const uint32_t n_ctx_limit = llama_n_ctx(ctx);
        if (tokens.size() > n_ctx_limit - 4) {
             tokens.erase(tokens.begin(), tokens.begin() + (tokens.size() - (n_ctx_limit - 4)));
        }

        // Prepare initial batch
        llama_batch batch = llama_batch_get_one(tokens.data(), tokens.size());

        fprintf(stderr, "[CORE] Tokens: %zu\n", tokens.size());

        // Decode prompt
        if (llama_decode(ctx, batch) != 0) {
            fprintf(stderr, "[CORE] ERR: Decode prompt failed\n");
            return "{\"error\": \"Failed to decode prompt\"}";
        }

        // Sampling initialization (Greedy for stability)
        struct llama_sampler* smpl = llama_sampler_init_greedy();
        
        std::string response = "";
        llama_token curr_token = -1;
        int n_gen = 0;
        const int max_gen = 256;

        fprintf(stderr, "[CORE] Generating: ");
        while (n_gen < max_gen) {
            curr_token = llama_sampler_sample(smpl, ctx, batch.n_tokens - 1);
            llama_sampler_accept(smpl, curr_token);

            if (llama_token_is_eog(vocab, curr_token)) {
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

            // Prepare next batch with the single sampled token
            batch = llama_batch_get_one(&curr_token, 1);
            // Increment position for the next decode
            for (int i = 0; i < batch.n_tokens; i++) {
                batch.pos[i] = tokens.size() + n_gen;
            }
            
            if (llama_decode(ctx, batch) != 0) {
                fprintf(stderr, " [ERR]\n");
                break;
            }
            n_gen++;
        }
        fprintf(stderr, "\n[CORE] Done. Length: %zu\n", response.length());

        llama_sampler_free(smpl);

        return response;
    }

private:
    struct llama_model* model;
    struct llama_context* ctx;
};

} // namespace ai_core
