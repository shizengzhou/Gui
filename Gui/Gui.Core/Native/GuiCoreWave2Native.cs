using System.Runtime.InteropServices;

namespace Gui.Term.Native;

[StructLayout(LayoutKind.Sequential)]
public struct GuiProgramStatus
{
    public uint StructSize;
    public int State;
    public int Kind;
    public int Progress;
    public uint Active;
    public uint Reserved;
}

internal static unsafe partial class GuiCoreNative
{
    [LibraryImport(LibName, EntryPoint = "gui_session_set_enquiry_response")]
    public static partial int gui_session_set_enquiry_response(ulong handle, byte* text, nuint len);

    [LibraryImport(LibName, EntryPoint = "gui_session_set_osc_color_report_format")]
    public static partial int gui_session_set_osc_color_report_format(ulong handle, byte* format, nuint len);

    [LibraryImport(LibName, EntryPoint = "gui_session_program_status")]
    public static partial int gui_session_program_status(ulong handle, GuiProgramStatus* out_status);

    [LibraryImport(LibName, EntryPoint = "gui_session_program_status_text")]
    public static partial int gui_session_program_status_text(ulong handle, int which, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_session_kitty_animation_tick")]
    public static partial int gui_session_kitty_animation_tick(ulong handle, ulong now_ms, ulong* out_next_ms, int* out_playing);

    [LibraryImport(LibName, EntryPoint = "gui_session_set_owner_attached")]
    public static partial int gui_session_set_owner_attached(ulong handle, int attached);

    [LibraryImport(LibName, EntryPoint = "gui_modifier_chord")]
    public static partial int gui_modifier_chord(byte* rules, nuint rules_len, uint physical_bits, uint* out_mods);

    [LibraryImport(LibName, EntryPoint = "gui_font_feature_name")]
    public static partial int gui_font_feature_name(byte* text, nuint len, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_font_feature_parse")]
    public static partial int gui_font_feature_parse(byte* text, nuint len, uint* out_tag, uint* out_parameter, int* out_ok);

    [LibraryImport(LibName, EntryPoint = "gui_link_path_resolve")]
    public static partial int gui_link_path_resolve(byte* text, nuint text_len, byte* cwd, nuint cwd_len, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_palette_matches")]
    public static partial int gui_palette_matches(byte* display, nuint dlen, byte* english, nuint elen, byte* query, nuint qlen, int* out_match);

    [LibraryImport(LibName, EntryPoint = "gui_palette_compare_labels")]
    public static partial int gui_palette_compare_labels(byte* left, nuint llen, byte* right, nuint rlen, int* out_cmp);

    [LibraryImport(LibName, EntryPoint = "gui_palette_match_ranges")]
    public static partial int gui_palette_match_ranges(byte* text, nuint tlen, byte* query, nuint qlen, uint* out_pairs, nuint pair_capacity, nuint* out_pair_count);

    [LibraryImport(LibName, EntryPoint = "gui_launch_arguments_parse")]
    public static partial int gui_launch_arguments_parse(byte* args_lines, nuint len, byte* dst, nuint cap, nuint* out_len);

    [LibraryImport(LibName, EntryPoint = "gui_color_report_apply")]
    public static partial int gui_color_report_apply(byte* data, nuint len, byte* format, nuint format_len, byte* dst, nuint cap, nuint* out_len, int* out_suppressed);

    [LibraryImport(LibName, EntryPoint = "gui_restore_without_dividers")]
    public static partial int gui_restore_without_dividers(byte* text, nuint len, byte* dst, nuint cap, nuint* out_len);
}
