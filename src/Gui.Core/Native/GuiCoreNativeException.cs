using System;

namespace Gui.Term.Native;

/// <summary>Raised when a guicore native call returns a non-success status code.</summary>
public class GuiCoreNativeException : Exception
{
    public int StatusCode { get; }

    public GuiCoreNativeException(int statusCode, string message)
        : base(message)
    {
        StatusCode = statusCode;
    }

    public GuiCoreNativeException(int statusCode, string message, Exception innerException)
        : base(message, innerException)
    {
        StatusCode = statusCode;
    }
}
