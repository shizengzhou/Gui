namespace Gui.Term;

/// <summary>Which DWM material a translucent window puts behind its content.</summary>
public enum BackdropKind
{
    Acrylic,
    Mica,
    MicaAlt,
}

/// <summary>
/// Resolves "window-backdrop" against what the running Windows build offers. The UI asks the
/// system which materials exist and passes the answers in, so the choice and its warning are
/// platform-neutral and testable.
/// </summary>
internal static class BackdropChoice
{
    public static (BackdropKind? Kind, string? Warning) Resolve(string wanted, bool windows11,
        bool micaSupported, bool acrylicSupported)
    {
        // Windows 11 is the only build with the other materials, and it keeps whatever the user
        // asked for as long as the system has it.
        if (windows11)
        {
            if (wanted == "acrylic") return (acrylicSupported ? BackdropKind.Acrylic : null, null);
            if (micaSupported) return (wanted == "micaalt" ? BackdropKind.MicaAlt : BackdropKind.Mica, null);
            if (!acrylicSupported) return (null, null);

            return (BackdropKind.Acrylic,
                $"window-backdrop = {wanted} is not available on this build of Windows; " +
                "the window layer uses acrylic");
        }

        // Windows 10 has neither Mica nor unblurred transparency, so the window layer can only
        // use acrylic there.
        if (!acrylicSupported) return (null, null);
        if (wanted != "acrylic")
        {
            return (BackdropKind.Acrylic,
                $"window-backdrop = {wanted} has no effect on Windows 10; " +
                "the window layer uses acrylic");
        }
        return (BackdropKind.Acrylic, null);
    }
}
