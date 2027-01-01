using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;

namespace Gui.Term.Native;

internal unsafe delegate int NativeBufferWriter(byte* dst, nuint cap, nuint* outLen);

/// <summary>
/// Source-generated P/Invoke surface for libguicore. Every parameter is a primitive or a
/// pointer to a blittable struct; strings are passed as UTF-8 byte buffers with explicit lengths.
/// </summary>
internal static unsafe partial class GuiCoreNative
{
    internal const string LibName = "guicore";

    private static readonly Lazy<bool> InitOnce = new(RegisterResolver, true);

    static GuiCoreNative()
    {
        EnsureInitialized();
    }

    public static void EnsureInitialized()
    {
        _ = InitOnce.Value;
    }

    private static bool RegisterResolver()
    {
        try
        {
            NativeLibrary.SetDllImportResolver(typeof(GuiCoreNative).Assembly, ResolveLibrary);
        }
        catch (InvalidOperationException)
        {
            // The host already installed a resolver on this assembly (e.g. Gui.AbiTests).
            // Defer to it; it either handles guicore itself or returns IntPtr.Zero so the
            // OS default loader resolves guicore.dll next to the executable.
        }
        return true;
    }

    internal static IntPtr ResolveLibrary(string libraryName, System.Reflection.Assembly assembly, DllImportSearchPath? searchPath)
    {
        if (string.Equals(libraryName, "ghostty-vt", StringComparison.Ordinal) ||
            string.Equals(libraryName, "ghostty-vt.dll", StringComparison.Ordinal))
        {
            string? ghosttyEnv = Environment.GetEnvironmentVariable("GUI_GHOSTTY_DLL");
            if (!string.IsNullOrWhiteSpace(ghosttyEnv) && File.Exists(ghosttyEnv))
                return NativeLibrary.Load(Path.GetFullPath(ghosttyEnv));
            return IntPtr.Zero;
        }

        if (!string.Equals(libraryName, LibName, StringComparison.Ordinal))
            return IntPtr.Zero;

        string fileName = LibraryFileName();
        string? envPath = Environment.GetEnvironmentVariable("GUI_CORE_NATIVE");
        if (!string.IsNullOrWhiteSpace(envPath) && File.Exists(envPath))
            return LoadWithSiblingGhostty(Path.GetFullPath(envPath));

        string baseDir = AppContext.BaseDirectory;
        string[] directDirs = { baseDir, Path.Combine(baseDir, "native") };
        foreach (string dir in directDirs)
        {
            string candidate = Path.Combine(dir, fileName);
            if (File.Exists(candidate))
                return LoadWithSiblingGhostty(candidate);
        }

        foreach (string root in new[] { baseDir, Directory.GetCurrentDirectory() })
        {
            string? dir = root;
            for (int depth = 0; dir != null && depth < 12; depth++)
            {
                foreach (string profile in new[] { "release", "debug" })
                {
                    string candidate = Path.Combine(dir, "native", "rust", "target", profile, fileName);
                    if (File.Exists(candidate))
                        return LoadWithSiblingGhostty(candidate);
                }

                DirectoryInfo? parent = Directory.GetParent(dir);
                if (parent == null) break;
                dir = parent.FullName;
            }
        }

        // Fall back to the OS default loader (PATH / rpath / loader cache).
        return IntPtr.Zero;
    }

    private static string LibraryFileName()
    {
        if (OperatingSystem.IsWindows()) return "guicore.dll";
        if (OperatingSystem.IsMacOS()) return "libguicore.dylib";
        return "libguicore.so";
    }

    private static IntPtr LoadWithSiblingGhostty(string guicorePath)
    {
        if (OperatingSystem.IsWindows())
        {
            string? dir = Path.GetDirectoryName(guicorePath);
            string? sibling = dir != null ? Path.Combine(dir, "ghostty-vt.dll") : null;
            if (sibling != null && File.Exists(sibling))
            {
                try { NativeLibrary.Load(sibling); } catch { }
            }

            string localGhostty = Path.Combine(AppContext.BaseDirectory, "ghostty-vt.dll");
            if (File.Exists(localGhostty))
            {
                try { NativeLibrary.Load(localGhostty); } catch { }
            }
        }
        else if (OperatingSystem.IsMacOS())
        {
            string? dir = Path.GetDirectoryName(guicorePath);
            string? sibling = dir != null ? Path.Combine(dir, "libghostty-vt.dylib") : null;
            if (sibling != null && File.Exists(sibling))
            {
                try { NativeLibrary.Load(sibling); } catch { }
            }
        }

        return NativeLibrary.Load(guicorePath);
    }

    public static string GetLastError()
    {
        EnsureInitialized();
        try
        {
            return ReadUtf8(static (byte* dst, nuint cap, nuint* outLen) => gui_last_error_copy(dst, cap, outLen));
        }
        catch
        {
            return string.Empty;
        }
    }

    public static void ThrowIfError(int status)
    {
        if (status == GuiCoreStatus.Ok) return;
        string detail = GetLastError();
        string message = $"guicore call failed with status {status}{StatusName(status)}" +
                         (string.IsNullOrEmpty(detail) ? string.Empty : $": {detail}");
        throw new GuiCoreNativeException(status, message);
    }

    private static string StatusName(int status) => status switch
    {
        GuiCoreStatus.Empty => " (EMPTY)",
        GuiCoreStatus.BufferTooSmall => " (BUFFER_TOO_SMALL)",
        GuiCoreStatus.InvalidArg => " (INVALID_ARG)",
        GuiCoreStatus.InvalidHandle => " (INVALID_HANDLE)",
        GuiCoreStatus.Unsupported => " (UNSUPPORTED)",
        GuiCoreStatus.Io => " (IO)",
        GuiCoreStatus.Panic => " (PANIC)",
        GuiCoreStatus.Ghostty => " (GHOSTTY)",
        GuiCoreStatus.Pending => " (PENDING)",
        _ => string.Empty,
    };

    /// <summary>Runs a two-phase byte-buffer call. EMPTY yields an empty array; binary bytes are never trimmed.</summary>
    public static byte[] ReadBytes(NativeBufferWriter writer)
    {
        EnsureInitialized();
        nuint needed = 0;
        int status = writer(null, (nuint)0, &needed);
        if (status == GuiCoreStatus.Empty) return Array.Empty<byte>();
        if (status != GuiCoreStatus.Ok && status != GuiCoreStatus.BufferTooSmall)
            ThrowIfError(status);

        for (int attempt = 0; attempt < 4; attempt++)
        {
            if (needed == 0) return Array.Empty<byte>();
            if (needed > int.MaxValue) throw new GuiCoreNativeException(GuiCoreStatus.InvalidArg, "guicore buffer size exceeds Int32.MaxValue.");

            byte[] buffer = new byte[(int)needed];
            nuint written = 0;
            fixed (byte* p = buffer)
            {
                status = writer(p, (nuint)buffer.Length, &written);
            }

            if (status == GuiCoreStatus.Empty) return Array.Empty<byte>();
            if (status == GuiCoreStatus.BufferTooSmall)
            {
                needed = written > needed ? written : (nuint)(buffer.Length * 2);
                continue;
            }

            ThrowIfError(status);
            int count = written == 0 || written > (nuint)buffer.Length ? buffer.Length : (int)written;
            if (count == buffer.Length) return buffer;
            Array.Resize(ref buffer, count);
            return buffer;
        }

        throw new GuiCoreNativeException(GuiCoreStatus.BufferTooSmall, "guicore buffer did not fit after four retries.");
    }

    public static string ReadUtf8(NativeBufferWriter writer)
    {
        byte[] bytes = ReadBytes(writer);
        return ReadUtf8StringFrom(bytes, (nuint)bytes.Length);
    }

    public static string ReadUtf8StringFrom(byte[] bytes, nuint written)
    {
        int len = written == 0 || written > (nuint)bytes.Length ? bytes.Length : (int)written;
        while (len > 0 && bytes[len - 1] == 0) len--;
        return Encoding.UTF8.GetString(bytes, 0, len);
    }

    internal static byte[] Utf8Bytes(string? text) =>
        string.IsNullOrEmpty(text) ? Array.Empty<byte>() : Encoding.UTF8.GetBytes(text);

    // ---- core / error ----

    [LibraryImport(LibName, EntryPoint = "gui_core_abi_version")]
    public static partial uint gui_core_abi_version();

    [LibraryImport(LibName, EntryPoint = "gui_core_ghostty_version")]
    public static partial int gui_core_ghostty_version(byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_last_error_copy")]
    public static partial int gui_last_error_copy(byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_sys_set_png_decoder")]
    public static partial int gui_sys_set_png_decoder(GuiPngDecoder* decoder);

    // ---- config ----

    [LibraryImport(LibName, EntryPoint = "gui_config_create")]
    public static partial int gui_config_create(ulong* out_handle);

    [LibraryImport(LibName, EntryPoint = "gui_config_parse")]
    public static partial int gui_config_parse(byte* text, nuint len, ulong* out_handle);

    [LibraryImport(LibName, EntryPoint = "gui_config_retain")]
    public static partial int gui_config_retain(ulong handle);

    [LibraryImport(LibName, EntryPoint = "gui_config_release")]
    public static partial int gui_config_release(ulong handle);

    [LibraryImport(LibName, EntryPoint = "gui_config_set")]
    public static partial int gui_config_set(ulong handle, byte* key, nuint key_len, byte* value, nuint value_len);

    [LibraryImport(LibName, EntryPoint = "gui_config_add")]
    public static partial int gui_config_add(ulong handle, byte* key, nuint key_len, byte* value, nuint value_len);

    [LibraryImport(LibName, EntryPoint = "gui_config_remove")]
    public static partial int gui_config_remove(ulong handle, byte* key, nuint key_len);

    [LibraryImport(LibName, EntryPoint = "gui_config_get")]
    public static partial int gui_config_get(ulong handle, byte* key, nuint key_len, nuint index, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_config_encode")]
    public static partial int gui_config_encode(ulong handle, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_config_apply_overrides")]
    public static partial int gui_config_apply_overrides(ulong handle, byte* text, nuint len);

    // ---- session ----

    [LibraryImport(LibName, EntryPoint = "gui_session_create")]
    public static partial int gui_session_create(ulong config_handle, byte* snapshot, nuint snapshot_len, ushort cols, ushort rows, GuiCallbacks* callbacks, ulong* out_handle);

    [LibraryImport(LibName, EntryPoint = "gui_session_retain")]
    public static partial int gui_session_retain(ulong handle);

    [LibraryImport(LibName, EntryPoint = "gui_session_release")]
    public static partial int gui_session_release(ulong handle);

    [LibraryImport(LibName, EntryPoint = "gui_session_clear_callbacks")]
    public static partial int gui_session_clear_callbacks(ulong handle);

    [LibraryImport(LibName, EntryPoint = "gui_session_stop")]
    public static partial int gui_session_stop(ulong handle);

    [LibraryImport(LibName, EntryPoint = "gui_session_start_pty")]
    public static partial int gui_session_start_pty(ulong handle, byte* command, nuint command_len, byte* cwd, nuint cwd_len, byte* term, nuint term_len, ushort cols, ushort rows, uint cell_w_px, uint cell_h_px, int integration_mode, byte* integration_features, nuint features_len);

    [LibraryImport(LibName, EntryPoint = "gui_session_feed_pty_output")]
    public static partial int gui_session_feed_pty_output(ulong handle, byte* data, nuint len);

    [LibraryImport(LibName, EntryPoint = "gui_session_notify_exit")]
    public static partial int gui_session_notify_exit(ulong handle, int exit_code);

    [LibraryImport(LibName, EntryPoint = "gui_session_write_input")]
    public static partial int gui_session_write_input(ulong handle, byte* data, nuint len);

    [LibraryImport(LibName, EntryPoint = "gui_session_drain_output_bytes")]
    public static partial int gui_session_drain_output_bytes(ulong handle, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_session_feed_vt")]
    public static partial int gui_session_feed_vt(ulong handle, byte* data, nuint len);

    [LibraryImport(LibName, EntryPoint = "gui_session_resize")]
    public static partial int gui_session_resize(ulong handle, ushort cols, ushort rows, uint cell_w_px, uint cell_h_px);

    [LibraryImport(LibName, EntryPoint = "gui_session_is_running")]
    public static partial int gui_session_is_running(ulong handle, int* out_running);

    [LibraryImport(LibName, EntryPoint = "gui_session_exit_code")]
    public static partial int gui_session_exit_code(ulong handle, int* out_code);

    [LibraryImport(LibName, EntryPoint = "gui_session_process_id")]
    public static partial int gui_session_process_id(ulong handle, uint* out_pid);

    [LibraryImport(LibName, EntryPoint = "gui_session_revision")]
    public static partial int gui_session_revision(ulong handle, ulong* out_revision);

    [LibraryImport(LibName, EntryPoint = "gui_session_working_directory")]
    public static partial int gui_session_working_directory(ulong handle, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_session_has_child_process")]
    public static partial int gui_session_has_child_process(ulong handle, int* out_has_child);

    [LibraryImport(LibName, EntryPoint = "gui_session_command_running")]
    public static partial int gui_session_command_running(ulong handle, int* out_running);

    [LibraryImport(LibName, EntryPoint = "gui_session_at_prompt")]
    public static partial int gui_session_at_prompt(ulong handle, int* out_at_prompt);

    [LibraryImport(LibName, EntryPoint = "gui_session_mode")]
    public static partial int gui_session_mode(ulong handle, ushort mode, int* out_set);

    [LibraryImport(LibName, EntryPoint = "gui_session_wait_change")]
    public static partial int gui_session_wait_change(ulong handle, uint timeout_ms, ulong* out_revision);

    [LibraryImport(LibName, EntryPoint = "gui_session_send_key")]
    public static partial int gui_session_send_key(ulong handle, int key, uint mods, uint action, byte* utf8, nuint utf8_len, uint unshifted_codepoint);

    [LibraryImport(LibName, EntryPoint = "gui_session_encode_mouse")]
    public static partial int gui_session_encode_mouse(ulong handle, int action, int button, uint mods, float cell_x, float cell_y, byte* dst, nuint cap, nuint* out_len, int* out_encoded);

    [LibraryImport(LibName, EntryPoint = "gui_session_paste_text")]
    public static partial int gui_session_paste_text(ulong handle, byte* text, nuint len);

    [LibraryImport(LibName, EntryPoint = "gui_session_set_selection")]
    public static partial int gui_session_set_selection(ulong handle, ushort start_x, ushort start_y, ushort end_x, ushort end_y);

    [LibraryImport(LibName, EntryPoint = "gui_session_clear_selection")]
    public static partial int gui_session_clear_selection(ulong handle);

    [LibraryImport(LibName, EntryPoint = "gui_session_has_selection")]
    public static partial int gui_session_has_selection(ulong handle, int* out_has);

    [LibraryImport(LibName, EntryPoint = "gui_session_copy_selection")]
    public static partial int gui_session_copy_selection(ulong handle, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_session_format")]
    public static partial int gui_session_format(ulong handle, uint emit_kind, int selection_only, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_session_format_full")]
    public static partial int gui_session_format_full(ulong handle, uint emit_kind, int selection_only, int history_only, int trim, int unwrap, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_session_adjust_selection")]
    public static partial int gui_session_adjust_selection(ulong handle, int adjustment, int* out_ok);

    [LibraryImport(LibName, EntryPoint = "gui_session_hyperlink_at")]
    public static partial int gui_session_hyperlink_at(ulong handle, ushort col, ushort row, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_session_scroll_delta")]
    public static partial int gui_session_scroll_delta(ulong handle, long rows);

    [LibraryImport(LibName, EntryPoint = "gui_session_scroll_to")]
    public static partial int gui_session_scroll_to(ulong handle, ulong row);

    [LibraryImport(LibName, EntryPoint = "gui_session_scroll_prompt")]
    public static partial int gui_session_scroll_prompt(ulong handle, long delta);

    [LibraryImport(LibName, EntryPoint = "gui_session_scroll_to_top")]
    public static partial int gui_session_scroll_to_top(ulong handle);

    [LibraryImport(LibName, EntryPoint = "gui_session_scroll_to_bottom")]
    public static partial int gui_session_scroll_to_bottom(ulong handle);

    [LibraryImport(LibName, EntryPoint = "gui_session_scrollbar")]
    public static partial int gui_session_scrollbar(ulong handle, GuiScrollbar* out_scrollbar);

    [LibraryImport(LibName, EntryPoint = "gui_session_search_set")]
    public static partial int gui_session_search_set(ulong handle, byte* needle, nuint needle_len);

    [LibraryImport(LibName, EntryPoint = "gui_session_search_step")]
    public static partial int gui_session_search_step(ulong handle, int forward);

    [LibraryImport(LibName, EntryPoint = "gui_session_search_stats")]
    public static partial int gui_session_search_stats(ulong handle, ulong* out_total, ulong* out_selected);

    [LibraryImport(LibName, EntryPoint = "gui_session_apply_theme")]
    public static partial int gui_session_apply_theme(ulong handle, GuiTheme* theme);

    [LibraryImport(LibName, EntryPoint = "gui_session_set_minimum_contrast")]
    public static partial int gui_session_set_minimum_contrast(ulong handle, float ratio);

    [LibraryImport(LibName, EntryPoint = "gui_session_set_scrollback_limits")]
    public static partial int gui_session_set_scrollback_limits(ulong handle, nuint max_bytes, nuint max_lines);

    [LibraryImport(LibName, EntryPoint = "gui_session_set_kitty_image_limit")]
    public static partial int gui_session_set_kitty_image_limit(ulong handle, nuint bytes);

    [LibraryImport(LibName, EntryPoint = "gui_session_set_title_report")]
    public static partial int gui_session_set_title_report(ulong handle, int enabled);

    [LibraryImport(LibName, EntryPoint = "gui_session_set_kitty_image_options")]
    public static partial int gui_session_set_kitty_image_options(ulong handle, ulong storage_limit, int file_enabled, byte* temp_dir, nuint temp_dir_len, int shared_mem_enabled);

    [LibraryImport(LibName, EntryPoint = "gui_session_set_mode_default")]
    public static partial int gui_session_set_mode_default(ulong handle, ushort mode, int enabled);

    [LibraryImport(LibName, EntryPoint = "gui_session_set_xt_checksum")]
    public static partial int gui_session_set_xt_checksum(ulong handle, int report, byte extension);

    [LibraryImport(LibName, EntryPoint = "gui_session_set_clipboard_policies")]
    public static partial int gui_session_set_clipboard_policies(ulong handle, int read_allowed, int write_allowed, ulong write_limit_bytes);

    [LibraryImport(LibName, EntryPoint = "gui_session_set_selection_screen")]
    public static partial int gui_session_set_selection_screen(ulong handle, ushort start_x, uint start_y, ushort end_x, uint end_y);

    [LibraryImport(LibName, EntryPoint = "gui_session_selection_screen_cells")]
    public static partial int gui_session_selection_screen_cells(ulong handle, ushort* out_start_x, uint* out_start_y, ushort* out_end_x, uint* out_end_y);

    [LibraryImport(LibName, EntryPoint = "gui_session_cursor_cell")]
    public static partial int gui_session_cursor_cell(ulong handle, ushort* out_x, ushort* out_y);

    [LibraryImport(LibName, EntryPoint = "gui_session_kitty_keyboard_flags")]
    public static partial int gui_session_kitty_keyboard_flags(ulong handle, uint* out_flags);

    [LibraryImport(LibName, EntryPoint = "gui_session_mouse_tracking_active")]
    public static partial int gui_session_mouse_tracking_active(ulong handle, int* out_active);

    [LibraryImport(LibName, EntryPoint = "gui_session_search_tick")]
    public static partial int gui_session_search_tick(ulong handle, long budget_ms, int* out_complete);

    [LibraryImport(LibName, EntryPoint = "gui_session_set_clipboard_text")]
    public static partial int gui_session_set_clipboard_text(ulong handle, byte* text, nuint len);

    [LibraryImport(LibName, EntryPoint = "gui_session_acquire_frame")]
    public static partial int gui_session_acquire_frame(ulong handle, ulong* out_frame);

    [LibraryImport(LibName, EntryPoint = "gui_frame_view")]
    public static partial int gui_frame_view(ulong frame, GuiFrameView* out_view);

    [LibraryImport(LibName, EntryPoint = "gui_frame_retain")]
    public static partial int gui_frame_retain(ulong frame);

    [LibraryImport(LibName, EntryPoint = "gui_frame_release")]
    public static partial int gui_frame_release(ulong frame);

    [LibraryImport(LibName, EntryPoint = "gui_session_kitty_image_info")]
    public static partial int gui_session_kitty_image_info(ulong handle, ulong image_id, uint* out_w, uint* out_h, uint* out_format, ulong* out_generation, nuint* out_pixel_len);

    [LibraryImport(LibName, EntryPoint = "gui_session_copy_kitty_image_pixels")]
    public static partial int gui_session_copy_kitty_image_pixels(ulong handle, ulong image_id, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_session_snapshot_encode")]
    public static partial int gui_session_snapshot_encode(ulong handle, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_snapshot_to_vt")]
    public static partial int gui_snapshot_to_vt(byte* snapshot, nuint snapshot_len, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_session_poll_events")]
    public static partial int gui_session_poll_events(ulong handle, ulong* out_events);

    [LibraryImport(LibName, EntryPoint = "gui_events_view")]
    public static partial int gui_events_view(ulong events, GuiEventsView* out_view);

    [LibraryImport(LibName, EntryPoint = "gui_events_retain")]
    public static partial int gui_events_retain(ulong events);

    [LibraryImport(LibName, EntryPoint = "gui_events_release")]
    public static partial int gui_events_release(ulong events);

    // ---- pure helpers ----

    [LibraryImport(LibName, EntryPoint = "gui_contrast_raise")]
    public static partial int gui_contrast_raise(uint fg_rgb, uint bg_rgb, float minimum, uint* out_fg_rgb);

    [LibraryImport(LibName, EntryPoint = "gui_contrast_ratio")]
    public static partial int gui_contrast_ratio(uint fg_rgb, uint bg_rgb, double* out_ratio);

    [LibraryImport(LibName, EntryPoint = "gui_kitty_image_fit")]
    public static partial int gui_kitty_image_fit(float box_x, float box_y, float box_w, float box_h, float src_w, float src_h, float scale, GuiFitRect* out_rect);

    [LibraryImport(LibName, EntryPoint = "gui_key_remap_match")]
    public static partial int gui_key_remap_match(byte* rules, nuint rules_len, int from_modifier, int right, int* out_modifier);

    [LibraryImport(LibName, EntryPoint = "gui_clipboard_html_from_plain")]
    public static partial int gui_clipboard_html_from_plain(byte* text, nuint len, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_clipboard_trim_trailing_spaces")]
    public static partial int gui_clipboard_trim_trailing_spaces(byte* text, nuint len, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_clipboard_is_unsafe_paste")]
    public static partial int gui_clipboard_is_unsafe_paste(byte* text, nuint len, int* out_unsafe);

    [LibraryImport(LibName, EntryPoint = "gui_clipboard_quote_path")]
    public static partial int gui_clipboard_quote_path(byte* path, nuint path_len, int style, byte* dst, nuint cap, nuint* out_len);
}
