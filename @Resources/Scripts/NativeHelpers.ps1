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

    [DllImport("shell32.dll", CharSet = CharSet.Auto)]
    public static extern uint ExtractIconEx(string szFileName, int nIconIndex, IntPtr[] phiconLarge, IntPtr[] phiconSmall, uint nIcons);
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    public static extern IntPtr SHGetFileInfo(string pszPath, uint dwFileAttributes, ref SHFILEINFO psfi, uint cbFileInfo, uint uFlags);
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
