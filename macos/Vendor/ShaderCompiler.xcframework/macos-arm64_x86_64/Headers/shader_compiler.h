// C ABI for the macOS Gui Shadertoy shader compiler.
//
// This wraps the same glslang + SPIRV-Cross pipeline Ghostty uses
// (src/renderer/shadertoy.zig) so a Shadertoy shader can be compiled to
// Metal Shading Language without a self-contained GLSL subset translator.
//
// Compilation is thread-safe after the first call; the underlying glslang
// process is initialized exactly once.

#ifndef GUI_SHADER_COMPILER_H
#define GUI_SHADER_COMPILER_H

#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Result codes returned by the compiler entry points.
enum {
    GUI_SHADER_OK = 0,
    /// The shader was rejected by glslang or SPIRV-Cross. `*out_error`
    /// contains the diagnostics.
    GUI_SHADER_ERROR_COMPILE = 1,
    /// Invalid arguments or the compiler could not be initialized.
    GUI_SHADER_ERROR_INVALID_ARGUMENT = 2,
    /// Out of memory while building the output.
    GUI_SHADER_ERROR_OUT_OF_MEMORY = 3,
};

/// Compile a Shadertoy shader source to Metal Shading Language.
///
/// The source is prepended with the verbatim Ghostty shadertoy prefix
/// (`shadertoy_prefix.glsl`) and compiled with glslang (GLSL, fragment,
/// Vulkan 1.2 client, SPIR-V 1.5) and SPIRV-Cross (MSL backend with
/// `MSL_ENABLE_DECORATION_BINDING`, matching Ghostty). The resulting MSL
/// exposes `main0` as the fragment entry point.
///
/// On GUI_SHADER_OK, `*out_msl` receives a NUL-terminated, heap-allocated
/// MSL string and `*out_error` is set to NULL. On failure, `*out_msl` is set
/// to NULL and `*out_error` receives a NUL-terminated diagnostic string.
/// Either output must be released with gui_shader_free().
int gui_shadertoy_compile_msl(
    const char *source,
    size_t source_len,
    char **out_msl,
    char **out_error);

/// Callback invoked for each member of the `Globals` uniform block with the
/// GLSL member name and its std140 byte offset, as reflected from the
/// compiled SPIR-V.
typedef void (*gui_shader_uniform_member_fn)(
    void *userdata,
    const char *name,
    unsigned int offset);

/// Reflect the std140 byte offsets of every member of the `Globals` uniform
/// block for a Shadertoy shader source.
///
/// On success returns GUI_SHADER_OK; diagnostics on failure are written to
/// `*out_error` (release with gui_shader_free()).
int gui_shadertoy_uniform_offsets(
    const char *source,
    size_t source_len,
    gui_shader_uniform_member_fn callback,
    void *userdata,
    char **out_error);

/// Release a string returned by this library.
void gui_shader_free(void *ptr);

/// Human-readable compiler versions ("glslang ... / SPIRV-Cross ...").
const char *gui_shader_compiler_version(void);

#ifdef __cplusplus
}
#endif

#endif
