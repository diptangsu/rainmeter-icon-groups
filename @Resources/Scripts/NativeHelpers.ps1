# NativeHelpers.ps1 - Win32 P/Invoke helpers (shell icons, window focus, dark titlebar, per-monitor DPI)

if (-not ([System.Management.Automation.PSTypeName]'IconExtractor').Type) {
    Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class IconExtractor {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct SHFILEINFO {
        public IntPtr hIcon;
        public int iIcon;
        public uint dwAttributes;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 260)]
        public string szDisplayName;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 80)]
        public string szTypeName;
    }

    [ComImport]
    [Guid("46EB5926-582E-4017-9FDF-E8998DAA0950")]
    [InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IImageList {
        [PreserveSig] int Add(IntPtr hbmImage, IntPtr hbmMask, ref int pi);
        [PreserveSig] int ReplaceIcon(int i, IntPtr hicon, ref int pi);
        [PreserveSig] int SetOverlayImage(IntPtr iImage, int iOverlay);
        [PreserveSig] int Replace(int i, IntPtr hbmImage, IntPtr hbmMask);
        [PreserveSig] int AddMasked(IntPtr hbmImage, uint crMask, ref int pi);
        [PreserveSig] int Draw(ref IMAGELISTDRAWPARAMS pimldp);
        [PreserveSig] int Remove(int i);
        [PreserveSig] int GetIcon(int i, int flags, out IntPtr picon);
        [PreserveSig] int GetImageInfo(int i, out IMAGEINFO pImageInfo);
        [PreserveSig] int Merge(int i1, IntPtr punk2, int i2, int dx, int dy, ref Guid riid, out IntPtr ppv);
        [PreserveSig] int Clone(ref Guid riid, out IntPtr ppv);
        [PreserveSig] int GetImageRect(int i, out RECT prc);
        [PreserveSig] int GetIconSize(ref int cx, ref int cy);
        [PreserveSig] int SetIconSize(int cx, int cy);
        [PreserveSig] int GetImageCount(ref int pi);
        [PreserveSig] int SetImageCount(int uNewCount);
        [PreserveSig] int SetBkColor(uint clrBk, out uint pclr);
        [PreserveSig] int GetBkColor(out uint pclr);
        [PreserveSig] int BeginDrag(int iTrack, int dxHotspot, int dyHotspot);
        [PreserveSig] int EndDrag();
        [PreserveSig] int DragEnter(IntPtr hwndLock, int x, int y);
        [PreserveSig] int DragLeave(IntPtr hwndLock);
        [PreserveSig] int DragMove(int x, int y);
        [PreserveSig] int SetDragCursorImage(IntPtr punkEmb, int iDrag, int dxHotspot, int dyHotspot);
        [PreserveSig] int DragShowNolock(int fShow);
        [PreserveSig] int GetDragImage(ref POINT ppt, ref POINT pptHotspot, ref Guid riid, out IntPtr ppv);
        [PreserveSig] int GetItemFlags(int i, ref uint dwFlags);
        [PreserveSig] int GetOverlayImage(int iOverlay, ref int piIndex);
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int x; public int y; }

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int left; public int top; public int right; public int bottom; }

    [StructLayout(LayoutKind.Sequential)]
    public struct IMAGEINFO {
        public IntPtr hbmImage;
        public IntPtr hbmMask;
        public int Unused1;
        public int Unused2;
        public RECT rcImage;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct IMAGELISTDRAWPARAMS {
        public int cbSize;
        public IntPtr himl;
        public int i;
        public IntPtr hdcDst;
        public int x;
        public int y;
        public int cx;
        public int cy;
        public int xBitmap;
        public int yBitmap;
        public uint rgbBk;
        public uint rgbFg;
        public uint fStyle;
        public uint dwRop;
        public uint fState;
        public uint Frame;
        public uint crEffect;
    }

    [DllImport("shell32.dll", CharSet = CharSet.Auto)]
    public static extern uint ExtractIconEx(string szFileName, int nIconIndex, IntPtr[] phiconLarge, IntPtr[] phiconSmall, uint nIcons);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern uint PrivateExtractIcons(string szFileName, int nIconIndex, int cxIcon, int cyIcon, IntPtr[] phicon, uint[] piconid, uint nIcons, uint flags);
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    public static extern IntPtr SHGetFileInfo(string pszPath, uint dwFileAttributes, ref SHFILEINFO psfi, uint cbFileInfo, uint uFlags);
    [DllImport("shell32.dll", EntryPoint = "#727")]
    public static extern int SHGetImageList(int iImageList, ref Guid riid, out IImageList ppv);
    [DllImport("user32.dll", SetLastError = true)]
    public static extern bool DestroyIcon(IntPtr hIcon);
    [DllImport("kernel32.dll")]
    public static extern IntPtr GetConsoleWindow();
    [DllImport("user32.dll")]
    public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern IntPtr FindWindow(string lpClassName, string lpWindowName);
    [DllImport("user32.dll")]
    public static extern bool IsIconic(IntPtr hWnd);
    [DllImport("user32.dll")]
    public static extern bool BringWindowToTop(IntPtr hWnd);
    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")]
    public static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);
    [DllImport("dwmapi.dll")]
    private static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);

    public static void SetDarkTitleBar(IntPtr hwnd, bool enabled) {
        if (hwnd == IntPtr.Zero) return;
        try {
            int val = enabled ? 1 : 0;
            if (DwmSetWindowAttribute(hwnd, 20, ref val, sizeof(int)) != 0) {
                DwmSetWindowAttribute(hwnd, 19, ref val, sizeof(int));
            }
            SetWindowPos(hwnd, IntPtr.Zero, 0, 0, 0, 0, 0x0037u);
        } catch { }
    }

    public static bool FocusWindowByTitle(string title) {
        if (string.IsNullOrEmpty(title)) return false;
        IntPtr hWnd = FindWindow(null, title);
        if (hWnd == IntPtr.Zero) return false;
        if (IsIconic(hWnd)) {
            ShowWindow(hWnd, 9); // SW_RESTORE
        } else {
            ShowWindow(hWnd, 5); // SW_SHOW
        }
        const uint SWP_NOMOVE = 0x0002u;
        const uint SWP_NOSIZE = 0x0001u;
        const uint SWP_SHOWWINDOW = 0x0040u;
        SetWindowPos(hWnd, new IntPtr(-1), 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_SHOWWINDOW);
        SetWindowPos(hWnd, new IntPtr(-2), 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_SHOWWINDOW);
        BringWindowToTop(hWnd);
        SetForegroundWindow(hWnd);
        return true;
    }

    public static IntPtr GetShellIconHandle(string path, bool isDirectory) {
        const uint SHGFI_ICON = 0x000000100u;
        const uint SHGFI_LARGEICON = 0x000000000u;
        const uint SHGFI_USEFILEATTRIBUTES = 0x000000010u;
        const uint FILE_ATTRIBUTE_DIRECTORY = 0x00000010u;
        const uint FILE_ATTRIBUTE_NORMAL = 0x00000080u;

        SHFILEINFO shfi = new SHFILEINFO();
        uint cbSize = (uint)Marshal.SizeOf(typeof(SHFILEINFO));

        if (!string.IsNullOrEmpty(path)) {
            SHGetFileInfo(path, 0u, ref shfi, cbSize, SHGFI_ICON | SHGFI_LARGEICON);
            if (shfi.hIcon != IntPtr.Zero) {
                return shfi.hIcon;
            }
        }

        shfi = new SHFILEINFO();
        uint attrs = isDirectory ? FILE_ATTRIBUTE_DIRECTORY : FILE_ATTRIBUTE_NORMAL;
        string fallbackName = isDirectory ? "folder" : (string.IsNullOrEmpty(path) ? "file" : path);
        SHGetFileInfo(fallbackName, attrs, ref shfi, cbSize, SHGFI_ICON | SHGFI_LARGEICON | SHGFI_USEFILEATTRIBUTES);
        return shfi.hIcon;
    }

    public static IntPtr ExtractSizedIconHandle(string filePath, int iconIndex, int desiredSize) {
        if (string.IsNullOrEmpty(filePath) || desiredSize <= 0) return IntPtr.Zero;
        try {
            IntPtr[] icons = new IntPtr[1];
            uint[] ids = new uint[1];
            uint count = PrivateExtractIcons(filePath, iconIndex, desiredSize, desiredSize, icons, ids, 1u, 0u);
            if (count > 0 && count != 0xFFFFFFFFu && icons[0] != IntPtr.Zero) {
                return icons[0];
            }
        } catch { }
        return IntPtr.Zero;
    }

    public static IntPtr GetShellImageListIconHandle(string path, bool isDirectory, int imageListId) {
        const uint SHGFI_SYSICONINDEX = 0x000004000u;
        const uint SHGFI_USEFILEATTRIBUTES = 0x000000010u;
        const uint FILE_ATTRIBUTE_DIRECTORY = 0x00000010u;
        const uint FILE_ATTRIBUTE_NORMAL = 0x00000080u;
        const int ILD_TRANSPARENT = 0x00000001;

        SHFILEINFO shfi = new SHFILEINFO();
        uint cbSize = (uint)Marshal.SizeOf(typeof(SHFILEINFO));
        IntPtr r = IntPtr.Zero;

        if (!string.IsNullOrEmpty(path)) {
            r = SHGetFileInfo(path, 0u, ref shfi, cbSize, SHGFI_SYSICONINDEX);
        }
        if (r == IntPtr.Zero || shfi.iIcon < 0) {
            shfi = new SHFILEINFO();
            uint attrs = isDirectory ? FILE_ATTRIBUTE_DIRECTORY : FILE_ATTRIBUTE_NORMAL;
            string fallbackName = isDirectory ? "folder" : (string.IsNullOrEmpty(path) ? "file" : path);
            r = SHGetFileInfo(fallbackName, attrs, ref shfi, cbSize, SHGFI_SYSICONINDEX | SHGFI_USEFILEATTRIBUTES);
        }
        if (r == IntPtr.Zero || shfi.iIcon < 0) return IntPtr.Zero;

        Guid iidIImageList = new Guid("46EB5926-582E-4017-9FDF-E8998DAA0950");
        IImageList iml = null;
        try {
            if (SHGetImageList(imageListId, ref iidIImageList, out iml) == 0 && iml != null) {
                IntPtr hIcon = IntPtr.Zero;
                if (iml.GetIcon(shfi.iIcon, ILD_TRANSPARENT, out hIcon) == 0 && hIcon != IntPtr.Zero) {
                    return hIcon;
                }
            }
        } catch { } finally {
            if (iml != null) {
                try { Marshal.ReleaseComObject(iml); } catch { }
            }
        }
        return IntPtr.Zero;
    }
}
"@ -ErrorAction SilentlyContinue
}

if (-not ([System.Management.Automation.PSTypeName]'MonitorMetricsHelper').Type) {
    Add-Type -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;

public class MonitorMetricsInfo {
    public string Device;
    public bool IsPrimary;
    public int Dpi;
    public int ScreenX;
    public int ScreenY;
    public int ScreenW;
    public int ScreenH;
    public int WorkX;
    public int WorkY;
    public int WorkW;
    public int WorkH;
}

public class MonitorMetricsHelper {
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT {
        public int Left;
        public int Top;
        public int Right;
        public int Bottom;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct MONITORINFOEX {
        public int cbSize;
        public RECT rcMonitor;
        public RECT rcWork;
        public uint dwFlags;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)]
        public string szDevice;
    }

    private delegate bool MonitorEnumDelegate(IntPtr hMonitor, IntPtr hdcMonitor, ref RECT lprcMonitor, IntPtr dwData);

    [DllImport("user32.dll")]
    private static extern bool EnumDisplayMonitors(IntPtr hdc, IntPtr lprcClip, MonitorEnumDelegate lpfnEnum, IntPtr dwData);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern bool GetMonitorInfo(IntPtr hMonitor, ref MONITORINFOEX lpmi);

    [DllImport("user32.dll")]
    private static extern IntPtr SetThreadDpiAwarenessContext(IntPtr dpiContext);

    [DllImport("shcore.dll")]
    private static extern int GetDpiForMonitor(IntPtr hmonitor, int dpiType, out uint dpiX, out uint dpiY);

    [DllImport("shcore.dll")]
    private static extern int GetProcessDpiAwareness(IntPtr hprocess, out int awareness);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern IntPtr OpenProcess(uint dwDesiredAccess, bool bInheritHandle, int dwProcessId);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool CloseHandle(IntPtr hObject);

    public static MonitorMetricsInfo[] GetMonitors() {
        var result = new List<MonitorMetricsInfo>();
        IntPtr prevCtx = IntPtr.Zero;
        try {
            // Switch only this thread temporarily to Per-Monitor-V2 to read true physical bounds & per-monitor DPI
            prevCtx = SetThreadDpiAwarenessContext(new IntPtr(-4));
        } catch { }

        try {
            EnumDisplayMonitors(IntPtr.Zero, IntPtr.Zero, delegate(IntPtr hMon, IntPtr hdc, ref RECT rc, IntPtr data) {
                var mi = new MONITORINFOEX();
                mi.cbSize = Marshal.SizeOf(typeof(MONITORINFOEX));
                if (GetMonitorInfo(hMon, ref mi)) {
                    uint dpiX = 96, dpiY = 96;
                    try {
                        if (GetDpiForMonitor(hMon, 0, out dpiX, out dpiY) != 0 || dpiX == 0) {
                            dpiX = 96;
                        }
                    } catch {
                        dpiX = 96;
                    }
                    result.Add(new MonitorMetricsInfo {
                        Device = mi.szDevice ?? "",
                        IsPrimary = (mi.dwFlags & 1u) != 0,
                        Dpi = (int)dpiX,
                        ScreenX = mi.rcMonitor.Left,
                        ScreenY = mi.rcMonitor.Top,
                        ScreenW = mi.rcMonitor.Right - mi.rcMonitor.Left,
                        ScreenH = mi.rcMonitor.Bottom - mi.rcMonitor.Top,
                        WorkX = mi.rcWork.Left,
                        WorkY = mi.rcWork.Top,
                        WorkW = mi.rcWork.Right - mi.rcWork.Left,
                        WorkH = mi.rcWork.Bottom - mi.rcWork.Top
                    });
                }
                return true;
            }, IntPtr.Zero);
        } finally {
            if (prevCtx != IntPtr.Zero) {
                try { SetThreadDpiAwarenessContext(prevCtx); } catch { }
            }
        }
        return result.ToArray();
    }

    public static int GetRainmeterDpiAwareness() {
        Process[] procs = null;
        try {
            procs = Process.GetProcessesByName("Rainmeter");
            if (procs == null || procs.Length == 0) return -1;
            IntPtr hProc = OpenProcess(0x1000u, false, procs[0].Id);
            if (hProc == IntPtr.Zero) return -1;
            try {
                int awareness = -1;
                if (GetProcessDpiAwareness(hProc, out awareness) == 0) {
                    return awareness;
                }
            } finally {
                CloseHandle(hProc);
            }
        } catch { } finally {
            if (procs != null) {
                foreach (var p in procs) {
                    try { p.Dispose(); } catch { }
                }
            }
        }
        return -1;
    }
}
"@
}
