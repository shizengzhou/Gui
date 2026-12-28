using System;
using System.Collections.Generic;
using System.Threading;

namespace Gui.Term.Native;

/// <summary>
/// Owns a native guicore configuration handle. Repeatable options keep multiple values:
/// <c>gui_config_get</c> uses <c>SIZE_MAX</c> for the last value and 0..N-1 for explicit positions.
/// </summary>
public sealed unsafe class GuiCoreConfig : IDisposable
{
    private ulong _handle;

    private GuiCoreConfig(ulong handle)
    {
        _handle = handle;
    }

    public ulong NativeHandle
    {
        get
        {
            ThrowIfDisposed();
            return _handle;
        }
    }

    public static GuiCoreConfig Create()
    {
        GuiCoreNative.EnsureInitialized();
        ulong handle = 0;
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_config_create(&handle));
        return new GuiCoreConfig(handle);
    }

    public static GuiCoreConfig Parse(string text)
    {
        return Parse(GuiCoreNative.Utf8Bytes(text));
    }

    public static GuiCoreConfig Parse(ReadOnlySpan<byte> utf8)
    {
        GuiCoreNative.EnsureInitialized();
        ulong handle = 0;
        fixed (byte* p = utf8)
        {
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_config_parse(p, (nuint)utf8.Length, &handle));
        }

        return new GuiCoreConfig(handle);
    }

    public void Retain()
    {
        ulong h = RequireHandle();
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_config_retain(h));
    }

    public GuiCoreConfig CloneReference()
    {
        ulong h = RequireHandle();
        GuiCoreNative.ThrowIfError(GuiCoreNative.gui_config_retain(h));
        return new GuiCoreConfig(h);
    }

    public void Release()
    {
        ulong h = Interlocked.Exchange(ref _handle, 0);
        if (h != 0)
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_config_release(h));
    }

    public void Set(string key, string value)
    {
        SetCore(key, value, add: false);
    }

    public void Add(string key, string value)
    {
        SetCore(key, value, add: true);
    }

    private void SetCore(string key, string value, bool add)
    {
        ulong h = RequireHandle();
        byte[] kb = GuiCoreNative.Utf8Bytes(key);
        byte[] vb = GuiCoreNative.Utf8Bytes(value);
        fixed (byte* kp = kb)
        fixed (byte* vp = vb)
        {
            int status = add
                ? GuiCoreNative.gui_config_add(h, kp, (nuint)kb.Length, vp, (nuint)vb.Length)
                : GuiCoreNative.gui_config_set(h, kp, (nuint)kb.Length, vp, (nuint)vb.Length);
            GuiCoreNative.ThrowIfError(status);
        }
    }

    public void Remove(string key)
    {
        ulong h = RequireHandle();
        byte[] kb = GuiCoreNative.Utf8Bytes(key);
        fixed (byte* kp = kb)
        {
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_config_remove(h, kp, (nuint)kb.Length));
        }
    }

    /// <summary>
    /// Returns the value at <paramref name="index"/> (0-based), or the last value when
    /// <paramref name="index"/> is negative. Returns null when unset or out of range.
    /// </summary>
    public string? Get(string key, int index = -1) =>
        index < 0 ? GetLast(key) : GetAt(key, index);

    /// <summary>Returns the last value for a key (passes <c>SIZE_MAX</c> to <c>gui_config_get</c>).</summary>
    public string? GetLast(string key) => GetValue(key, GuiCoreConstants.ConfigIndexLast);

    /// <summary>Returns the 0-based value for a repeatable key.</summary>
    public string? GetAt(string key, int index)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(index);
        return GetValue(key, (nuint)index);
    }

    private string? GetValue(string key, nuint index)
    {
        ulong h = RequireHandle();
        byte[] kb = GuiCoreNative.Utf8Bytes(key);
        fixed (byte* kp = kb)
        {
            nuint needed = 0;
            int status = GuiCoreNative.gui_config_get(h, kp, (nuint)kb.Length, index, null, 0, &needed);
            if (status == GuiCoreStatus.Empty) return null;
            GuiCoreNative.ThrowIfError(status);

            for (int attempt = 0; attempt < 4; attempt++)
            {
                int cap = needed == 0 ? 1 : checked((int)needed);
                byte[] buffer = new byte[cap];
                nuint written = 0;
                fixed (byte* bp = buffer)
                {
                    status = GuiCoreNative.gui_config_get(h, kp, (nuint)kb.Length, index, bp, (nuint)buffer.Length, &written);
                }

                if (status == GuiCoreStatus.Empty) return null;
                if (status == GuiCoreStatus.BufferTooSmall)
                {
                    needed = written > (nuint)buffer.Length ? written : (nuint)(buffer.Length * 2);
                    continue;
                }

                GuiCoreNative.ThrowIfError(status);
                return GuiCoreNative.ReadUtf8StringFrom(buffer, written);
            }

            throw new GuiCoreNativeException(GuiCoreStatus.BufferTooSmall, "gui_config_get buffer retry limit exceeded.");
        }
    }

    public string Encode()
    {
        ulong h = RequireHandle();
        return GuiCoreNative.ReadUtf8((byte* dst, nuint cap, nuint* outLen) => GuiCoreNative.gui_config_encode(h, dst, cap, outLen));
    }

    public void ApplyOverrides(string newlineSeparated) =>
        ApplyOverrides(new[] { newlineSeparated });

    public void ApplyOverrides(IEnumerable<string> overrides)
    {
        ArgumentNullException.ThrowIfNull(overrides);
        string joined = string.Join("\n", overrides);
        ulong h = RequireHandle();
        byte[] bytes = GuiCoreNative.Utf8Bytes(joined);
        fixed (byte* p = bytes)
        {
            GuiCoreNative.ThrowIfError(GuiCoreNative.gui_config_apply_overrides(h, p, (nuint)bytes.Length));
        }
    }

    public void Dispose()
    {
        ulong h = Interlocked.Exchange(ref _handle, 0);
        if (h != 0)
        {
            try { GuiCoreNative.gui_config_release(h); } catch { }
        }

        GC.SuppressFinalize(this);
    }

    ~GuiCoreConfig()
    {
        ulong h = Interlocked.Exchange(ref _handle, 0);
        if (h != 0)
        {
            try { GuiCoreNative.gui_config_release(h); } catch { }
        }
    }

    private ulong RequireHandle()
    {
        ThrowIfDisposed();
        return _handle;
    }

    private void ThrowIfDisposed()
    {
        ObjectDisposedException.ThrowIf(_handle == 0, this);
    }
}
