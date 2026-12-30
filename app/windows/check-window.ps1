# Opens the built app, checks it stays up and that its window refuses to
# shrink below its minimum, and saves a screenshot at each size.
param([string]$OutDir = "shots")
$ErrorActionPreference = "Stop"

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class Win {
  [StructLayout(LayoutKind.Sequential)]
  public struct Rect { public int Left, Top, Right, Bottom; }
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out Rect r);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int t, bool repaint);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern uint GetDpiForWindow(IntPtr h);
}
"@
[void][Win]::SetProcessDPIAware()
New-Item -ItemType Directory -Force $OutDir | Out-Null

function Save-Shot([string]$Name) {
  $area = [System.Windows.Forms.SystemInformation]::VirtualScreen
  $image = New-Object System.Drawing.Bitmap $area.Width, $area.Height
  $graphics = [System.Drawing.Graphics]::FromImage($image)
  $graphics.CopyFromScreen($area.Location, [System.Drawing.Point]::Empty, $area.Size)
  $image.Save((Join-Path (Resolve-Path $OutDir) "$Name.png"))
}

# Kept in step with kMinimumWidth and kMinimumHeight in win32_window.cpp.
$minWidth = 480
$minHeight = 540

$exe = Join-Path $PSScriptRoot "../build/windows/x64/runner/Release/Skippy.exe"
$app = Start-Process $exe -PassThru
Start-Sleep -Seconds 20
$app.Refresh()
if ($app.HasExited) { throw "The app closed with code $($app.ExitCode)" }
$window = $app.MainWindowHandle
if ($window -eq [IntPtr]::Zero) { throw "The app opened no window" }
[void][Win]::SetForegroundWindow($window)
Save-Shot "opened"

[void][Win]::MoveWindow($window, 0, 0, 200, 200, $true)
Start-Sleep -Seconds 3
$rect = New-Object Win+Rect
[void][Win]::GetWindowRect($window, [ref]$rect)
$scale = [Win]::GetDpiForWindow($window) / 96
$width = ($rect.Right - $rect.Left) / $scale
$height = ($rect.Bottom - $rect.Top) / $scale
Save-Shot "smallest"
Stop-Process $app

Write-Output "Asked for 200x200, got ${width}x${height}"
if ([Math]::Abs($width - $minWidth) -gt 1 -or [Math]::Abs($height - $minHeight) -gt 1) {
  throw "Expected ${minWidth}x${minHeight}"
}
