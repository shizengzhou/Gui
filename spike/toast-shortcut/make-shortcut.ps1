$ErrorActionPreference='Stop'
$lnk = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Gui Spike P0.lnk'
$exe = 'D:\source\repos\Gui-spike\spike\target\release\gui-spike.exe'
$ws = New-Object -ComObject WScript.Shell
$sc = $ws.CreateShortcut($lnk)
$sc.TargetPath = $exe
$sc.WorkingDirectory = Split-Path $exe
$sc.Save()
Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices;
[ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IPropertyStore {
    [PreserveSig] int GetCount(out uint c);
    [PreserveSig] int GetAt(uint i, out PROPERTYKEY k);
    [PreserveSig] int GetValue(ref PROPERTYKEY k, out PROPVARIANT v);
    [PreserveSig] int SetValue(ref PROPERTYKEY k, ref PROPVARIANT v);
    [PreserveSig] int Commit();
}
[StructLayout(LayoutKind.Sequential, Pack=4)] public struct PROPERTYKEY { public Guid fmtid; public uint pid; }
[StructLayout(LayoutKind.Sequential)] public struct PROPVARIANT { public ushort vt; public ushort r1; public ushort r2; public ushort r3; public IntPtr p; public IntPtr p2; }
public static class P {
    [DllImport("shell32.dll", CharSet=CharSet.Unicode)] static extern int SHGetPropertyStoreFromParsingName(string path, IntPtr pbc, uint flags, ref Guid riid, out IPropertyStore store);
    public static void SetAumid(string lnk, string aumid) {
        var iid = new Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99");
        IPropertyStore store; int hr = SHGetPropertyStoreFromParsingName(lnk, IntPtr.Zero, 2, ref iid, out store);
        if (hr != 0) throw new Exception("store " + hr);
        var key = new PROPERTYKEY { fmtid = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"), pid = 5 };
        var pv = new PROPVARIANT { vt = 31, p = Marshal.StringToCoTaskMemUni(aumid) };
        hr = store.SetValue(ref key, ref pv);
        Marshal.FreeCoTaskMem(pv.p);
        if (hr != 0) throw new Exception("set " + hr);
        hr = store.Commit();
        if (hr != 0) throw new Exception("commit " + hr);
    }
}
"@
[P]::SetAumid($lnk, 'GuiSpike.P0')
$folder = (New-Object -ComObject Shell.Application).Namespace((Split-Path $lnk))
Write-Host ('aumid=' + $folder.ParseName('Gui Spike P0.lnk').ExtendedProperty('System.AppUserModel.ID'))
