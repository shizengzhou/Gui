// Shadertoy -> MSL compiler shim for Gui.macOS.
//
// Mirrors Ghostty's src/renderer/shadertoy.zig compilation pipeline:
//   1. prepend the verbatim shadertoy_prefix.glsl to the user source
//   2. glslang: GLSL fragment, Vulkan 1.2 client, SPIR-V 1.5 target
//   3. SPIRV-Cross: MSL backend with MSL_ENABLE_DECORATION_BINDING
//
// The shadertoy prefix and the glslang build_info override are copied
// verbatim from Ghostty (https://github.com/ghostty-org/ghostty) and remain
// under their original licenses (MIT for Ghostty; BSD-2-Clause / Apache-2.0
// for glslang and SPIRV-Cross).

#include "shader_compiler.h"

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <mutex>
#include <string>
#include <vector>

#include "glslang/Include/glslang_c_interface.h"
#include "glslang/Public/resource_limits_c.h"
#include "spirv_cross_c.h"

#include "shadertoy_prefix.inc"

namespace {

std::once_flag g_glslang_init_once;
bool g_glslang_init_ok = false;

// glslang keeps process-wide state and is not documented as safe for
// parallel compilation; serialize compile calls instead of risking it.
std::mutex g_compile_mutex;

char *dupString(const std::string &value) {
    char *out = static_cast<char *>(std::malloc(value.size() + 1));
    if (!out) return nullptr;
    std::memcpy(out, value.data(), value.size());
    out[value.size()] = '\0';
    return out;
}

char *dupCString(const char *value) {
    if (!value) return dupString(std::string());
    return dupString(std::string(value));
}

void appendSection(std::string &out, const char *label, const char *text) {
    if (!text || text[0] == '\0') return;
    if (!out.empty()) out += '\n';
    out += label;
    out += ":\n";
    out += text;
    size_t end = out.size();
    while (end > 0 && (out[end - 1] == '\n' || out[end - 1] == '\r')) end--;
    out.resize(end);
}

void appendErrorText(std::string &out, const char *label, const char *text) {
    if (!text || text[0] == '\0') return;
    if (!out.empty()) out += '\n';
    out += label;
    out += ": ";
    out += text;
}

struct SpirvResult {
    std::vector<uint32_t> words;
    std::string error;
    bool ok = false;
};

/// Run Ghostty's GLSL -> SPIR-V step (shadertoy.zig spirvFromGlsl).
SpirvResult glslToSpirv(const std::string &source) {
    SpirvResult result;

    glslang_input_t input{};
    input.language = GLSLANG_SOURCE_GLSL;
    input.stage = GLSLANG_STAGE_FRAGMENT;
    input.client = GLSLANG_CLIENT_VULKAN;
    input.client_version = GLSLANG_TARGET_VULKAN_1_2;
    input.target_language = GLSLANG_TARGET_SPV;
    input.target_language_version = GLSLANG_TARGET_SPV_1_5;
    input.code = source.c_str();
    input.default_version = 100;
    input.default_profile = GLSLANG_NO_PROFILE;
    input.force_default_version_and_profile = 0;
    input.forward_compatible = 0;
    input.messages = GLSLANG_MSG_DEFAULT_BIT;
    input.resource = glslang_default_resource();

    glslang_shader_t *shader = glslang_shader_create(&input);
    if (!shader) {
        result.error = "glslang: failed to create shader";
        return result;
    }
    struct ShaderGuard {
        glslang_shader_t *shader;
        ~ShaderGuard() { if (shader) glslang_shader_delete(shader); }
    } shader_guard{shader};

    auto collectShaderLog = [&](const char *stage) {
        std::string log;
        appendSection(log, "glslang", glslang_shader_get_info_log(shader));
        appendSection(log, "glslang debug", glslang_shader_get_info_debug_log(shader));
        if (log.empty()) {
            log = stage;
        } else {
            log = std::string(stage) + "\n" + log;
        }
        result.error = log;
    };

    if (glslang_shader_preprocess(shader, &input) == 0) {
        collectShaderLog("glslang preprocess failed");
        return result;
    }
    if (glslang_shader_parse(shader, &input) == 0) {
        collectShaderLog("glslang parse failed");
        return result;
    }

    glslang_program_t *program = glslang_program_create();
    if (!program) {
        result.error = "glslang: failed to create program";
        return result;
    }
    struct ProgramGuard {
        glslang_program_t *program;
        ~ProgramGuard() { if (program) glslang_program_delete(program); }
    } program_guard{program};

    glslang_program_add_shader(program, shader);
    if (glslang_program_link(
            program,
            GLSLANG_MSG_SPV_RULES_BIT | GLSLANG_MSG_VULKAN_RULES_BIT) == 0) {
        std::string log;
        appendSection(log, "glslang", glslang_program_get_info_log(program));
        appendSection(log, "glslang debug", glslang_program_get_info_debug_log(program));
        if (log.empty()) {
            result.error = "glslang link failed";
        } else {
            result.error = "glslang link failed\n" + log;
        }
        return result;
    }

    glslang_program_SPIRV_generate(program, GLSLANG_STAGE_FRAGMENT);
    const size_t word_count = glslang_program_SPIRV_get_size(program);
    unsigned int *spirv = glslang_program_SPIRV_get_ptr(program);
    if (!spirv || word_count == 0) {
        result.error = "glslang: SPIR-V generation produced no output";
        return result;
    }
    result.words.assign(spirv, spirv + word_count);
    result.ok = true;
    return result;
}

struct SpvcContextGuard {
    spvc_context context = nullptr;
    ~SpvcContextGuard() {
        if (context) spvc_context_destroy(context);
    }
};

}  // namespace

extern "C" {

int gui_shadertoy_compile_msl(
    const char *source,
    size_t source_len,
    char **out_msl,
    char **out_error) {
    if (out_msl) *out_msl = nullptr;
    if (out_error) *out_error = nullptr;
    if (!source || !out_msl || !out_error) {
        return GUI_SHADER_ERROR_INVALID_ARGUMENT;
    }

    std::lock_guard<std::mutex> lock(g_compile_mutex);
    std::call_once(g_glslang_init_once, []() {
        g_glslang_init_ok = glslang_initialize_process() != 0;
    });
    if (!g_glslang_init_ok) {
        char *err = dupString("glslang: process initialization failed");
        if (!err) return GUI_SHADER_ERROR_OUT_OF_MEMORY;
        *out_error = err;
        return GUI_SHADER_ERROR_COMPILE;
    }

    // Ghostty glslFromShader: prefix + "\n\n" + user source.
    std::string glsl;
    glsl.reserve(sizeof(kShadertoyPrefix) + 2 + source_len);
    glsl.append(reinterpret_cast<const char *>(kShadertoyPrefix), sizeof(kShadertoyPrefix));
    glsl.append("\n\n");
    glsl.append(source, source_len);

    SpirvResult spirv = glslToSpirv(glsl);
    if (!spirv.ok) {
        char *err = dupString(spirv.error);
        if (!err) return GUI_SHADER_ERROR_OUT_OF_MEMORY;
        *out_error = err;
        return GUI_SHADER_ERROR_COMPILE;
    }

    // SPIRV-Cross MSL backend (shadertoy.zig mslFromSpv / spvCross).
    SpvcContextGuard ctx_guard;
    if (spvc_context_create(&ctx_guard.context) != SPVC_SUCCESS) {
        char *err = dupString("spirv-cross: failed to create context");
        if (!err) return GUI_SHADER_ERROR_OUT_OF_MEMORY;
        *out_error = err;
        return GUI_SHADER_ERROR_COMPILE;
    }

    std::string spvc_error;
    auto error_callback = [](void *userdata, const char *message) {
        if (!message) return;
        std::string *out = static_cast<std::string *>(userdata);
        if (!out->empty()) *out += '\n';
        *out += "spirv-cross: ";
        *out += message;
    };
    spvc_context_set_error_callback(ctx_guard.context, error_callback, &spvc_error);

    auto failWithSpvc = [&](const char *fallback) -> int {
        std::string message;
        if (!spvc_error.empty()) {
            message = spvc_error;
        } else if (const char *last = spvc_context_get_last_error_string(ctx_guard.context)) {
            message = std::string("spirv-cross: ") + last;
        } else {
            message = std::string("spirv-cross: ") + fallback;
        }
        char *err = dupString(message);
        if (!err) return GUI_SHADER_ERROR_OUT_OF_MEMORY;
        *out_error = err;
        return GUI_SHADER_ERROR_COMPILE;
    };

    spvc_parsed_ir ir = nullptr;
    if (spvc_context_parse_spirv(
            ctx_guard.context,
            spirv.words.data(),
            spirv.words.size(),
            &ir) != SPVC_SUCCESS) {
        return failWithSpvc("failed to parse SPIR-V");
    }

    spvc_compiler compiler = nullptr;
    if (spvc_context_create_compiler(
            ctx_guard.context,
            SPVC_BACKEND_MSL,
            ir,
            SPVC_CAPTURE_MODE_TAKE_OWNERSHIP,
            &compiler) != SPVC_SUCCESS) {
        return failWithSpvc("failed to create MSL compiler");
    }

    spvc_compiler_options options = nullptr;
    if (spvc_compiler_create_compiler_options(compiler, &options) != SPVC_SUCCESS) {
        return failWithSpvc("failed to create compiler options");
    }
    // Same option Ghostty sets: the shader prefix places the Globals
    // uniform block at binding 1, which maps to fragment buffer(1).
    if (spvc_compiler_options_set_bool(
            options,
            SPVC_COMPILER_OPTION_MSL_ENABLE_DECORATION_BINDING,
            SPVC_TRUE) != SPVC_SUCCESS) {
        return failWithSpvc("failed to enable decoration binding");
    }
    if (spvc_compiler_install_compiler_options(compiler, options) != SPVC_SUCCESS) {
        return failWithSpvc("failed to install compiler options");
    }

    const char *result = nullptr;
    if (spvc_compiler_compile(compiler, &result) != SPVC_SUCCESS || !result) {
        return failWithSpvc("failed to compile MSL");
    }

    char *msl = dupCString(result);
    if (!msl) return GUI_SHADER_ERROR_OUT_OF_MEMORY;
    *out_msl = msl;
    return GUI_SHADER_OK;
}

int gui_shadertoy_uniform_offsets(
    const char *source,
    size_t source_len,
    gui_shader_uniform_member_fn callback,
    void *userdata,
    char **out_error) {
    if (out_error) *out_error = nullptr;
    if (!source || !callback || !out_error) {
        return GUI_SHADER_ERROR_INVALID_ARGUMENT;
    }

    std::lock_guard<std::mutex> lock(g_compile_mutex);
    std::call_once(g_glslang_init_once, []() {
        g_glslang_init_ok = glslang_initialize_process() != 0;
    });
    if (!g_glslang_init_ok) {
        char *err = dupString("glslang: process initialization failed");
        if (!err) return GUI_SHADER_ERROR_OUT_OF_MEMORY;
        *out_error = err;
        return GUI_SHADER_ERROR_COMPILE;
    }

    std::string glsl;
    glsl.reserve(sizeof(kShadertoyPrefix) + 2 + source_len);
    glsl.append(reinterpret_cast<const char *>(kShadertoyPrefix), sizeof(kShadertoyPrefix));
    glsl.append("\n\n");
    glsl.append(source, source_len);

    SpirvResult spirv = glslToSpirv(glsl);
    if (!spirv.ok) {
        char *err = dupString(spirv.error);
        if (!err) return GUI_SHADER_ERROR_OUT_OF_MEMORY;
        *out_error = err;
        return GUI_SHADER_ERROR_COMPILE;
    }

    SpvcContextGuard ctx_guard;
    if (spvc_context_create(&ctx_guard.context) != SPVC_SUCCESS) {
        char *err = dupString("spirv-cross: failed to create context");
        if (!err) return GUI_SHADER_ERROR_OUT_OF_MEMORY;
        *out_error = err;
        return GUI_SHADER_ERROR_COMPILE;
    }
    std::string spvc_error;
    auto error_callback = [](void *ud, const char *message) {
        if (!message) return;
        std::string *out = static_cast<std::string *>(ud);
        if (!out->empty()) *out += '\n';
        *out += "spirv-cross: ";
        *out += message;
    };
    spvc_context_set_error_callback(ctx_guard.context, error_callback, &spvc_error);

    auto failWithSpvc = [&](const char *fallback) -> int {
        std::string message;
        if (!spvc_error.empty()) {
            message = spvc_error;
        } else if (const char *last = spvc_context_get_last_error_string(ctx_guard.context)) {
            message = std::string("spirv-cross: ") + last;
        } else {
            message = std::string("spirv-cross: ") + fallback;
        }
        char *err = dupString(message);
        if (!err) return GUI_SHADER_ERROR_OUT_OF_MEMORY;
        *out_error = err;
        return GUI_SHADER_ERROR_COMPILE;
    };

    spvc_parsed_ir ir = nullptr;
    if (spvc_context_parse_spirv(
            ctx_guard.context,
            spirv.words.data(),
            spirv.words.size(),
            &ir) != SPVC_SUCCESS) {
        return failWithSpvc("failed to parse SPIR-V");
    }

    spvc_compiler compiler = nullptr;
    if (spvc_context_create_compiler(
            ctx_guard.context,
            SPVC_BACKEND_NONE,
            ir,
            SPVC_CAPTURE_MODE_TAKE_OWNERSHIP,
            &compiler) != SPVC_SUCCESS) {
        return failWithSpvc("failed to create reflection compiler");
    }

    spvc_resources resources = nullptr;
    if (spvc_compiler_create_shader_resources(compiler, &resources) != SPVC_SUCCESS) {
        return failWithSpvc("failed to create shader resources");
    }
    const spvc_reflected_resource *blocks = nullptr;
    size_t block_count = 0;
    if (spvc_resources_get_resource_list_for_type(
            resources,
            SPVC_RESOURCE_TYPE_UNIFORM_BUFFER,
            &blocks,
            &block_count) != SPVC_SUCCESS) {
        return failWithSpvc("failed to enumerate uniform buffers");
    }
    if (block_count == 0) {
        char *err = dupString("spirv-cross: no uniform buffer in compiled shader");
        if (!err) return GUI_SHADER_ERROR_OUT_OF_MEMORY;
        *out_error = err;
        return GUI_SHADER_ERROR_COMPILE;
    }

    bool emitted = false;
    for (size_t b = 0; b < block_count; ++b) {
        const spvc_type_id base_type_id = blocks[b].base_type_id;
        const spvc_type type = spvc_compiler_get_type_handle(compiler, base_type_id);
        if (!type) continue;
        const unsigned member_count = spvc_type_get_num_member_types(type);
        if (member_count == 0) continue;
        for (unsigned i = 0; i < member_count; ++i) {
            const char *name = spvc_compiler_get_member_name(compiler, base_type_id, i);
            if (!name) continue;
            unsigned int offset = 0;
            if (spvc_compiler_type_struct_member_offset(compiler, type, i, &offset) != SPVC_SUCCESS) {
                continue;
            }
            callback(userdata, name, offset);
        }
        emitted = true;
    }
    if (!emitted) {
        char *err = dupString("spirv-cross: uniform block has no members");
        if (!err) return GUI_SHADER_ERROR_OUT_OF_MEMORY;
        *out_error = err;
        return GUI_SHADER_ERROR_COMPILE;
    }
    return GUI_SHADER_OK;
}

void gui_shader_free(void *ptr) {
    std::free(ptr);
}

const char *gui_shader_compiler_version(void) {
    return "glslang 14.2.0 + SPIRV-Cross 13.1.1 (Ghostty deps.files.ghostty.org builds)";
}

}  // extern "C"
