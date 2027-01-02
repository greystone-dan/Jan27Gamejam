<#
Films on the PC's graphics card without showing anything: Godot runs on a second, hidden Windows desktop.
No window, no taskbar button, no stolen focus, no sound. It never falls back to the desktop in use.

  powershell -ExecutionPolicy Bypass -File tools\film\pc.ps1 -Script res://tools/film/smoke.gd -Out C:\...\cuts.ogv -Set "W=before,cuts,after"

-Project  folder with project.godot (default: the one this script is in)
-Out      .ogv (small, easy to send) or .avi (big). The log is written beside it.
-Set      NAME=value settings the film script reads; several as "A=1;B=2". Starting the game takes longest, so film many shots in one go
-More     further arguments for Godot, such as "--rendering-method","gl_compatibility"
-Smooth   edge smoothing as the project has it; off by default
-Limit    seconds before it is stopped
Run one at a time. Import the project first (-Import) when files changed.
#>
param(
	[string]$Script = "",
	[string]$Out = "",
	[string]$Project = (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent),
	[int]$Width = 1280, [int]$Height = 720, [int]$Fps = 30,
	[string[]]$Set = @(), [string[]]$More = @(),
	[switch]$Smooth, [switch]$Import,
	[int]$Limit = 600,
	[string]$Godot = $env:GODOT
)
$ErrorActionPreference = "Stop"
if (-not $Godot) {
	$found = Get-Command godot, godot4, Godot_v4.8* -ErrorAction SilentlyContinue | Select-Object -First 1
	if (-not $found) { throw "Godot not found. Pass -Godot <path to the exe>, or set GODOT." }
	$Godot = $found.Source
}
$Project = (Resolve-Path $Project).Path
if (-not (Test-Path (Join-Path $Project "project.godot"))) { throw "No project.godot in $Project" }

if ($Import) {
	# Headless: no window of any kind.
	& $Godot --headless --path $Project --import 2>&1 | Out-Null
	Write-Output "imported, exit $LASTEXITCODE"
	if (-not $Script) { exit 0 }
}
if (-not $Script -or -not $Out) { throw "Give -Script and -Out." }

Add-Type -TypeDefinition @"
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Text;
public static class HiddenDesktop {
	[StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
	struct Startup {
		public int cb; public string reserved; public string desktop; public string title;
		public int x, y, w, h, cols, rows, fill, flags; public short show, reserved2;
		public IntPtr reserved3, input, output, error;
	}
	[StructLayout(LayoutKind.Sequential)]
	struct Started { public IntPtr process, thread; public int pid, tid; }
	[DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
	static extern IntPtr CreateDesktopW(string name, IntPtr device, IntPtr mode, int flags, uint access, IntPtr security);
	[DllImport("user32.dll", SetLastError = true)] static extern bool CloseDesktop(IntPtr desktop);
	[DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
	static extern bool CreateProcessW(string app, StringBuilder line, IntPtr a, IntPtr b, bool inherit, uint flags, IntPtr env, string dir, ref Startup s, out Started p);
	[DllImport("kernel32.dll", SetLastError = true)] static extern uint WaitForSingleObject(IntPtr h, uint ms);
	[DllImport("kernel32.dll", SetLastError = true)] static extern bool GetExitCodeProcess(IntPtr h, out int code);
	[DllImport("kernel32.dll", SetLastError = true)] static extern bool TerminateProcess(IntPtr h, uint code);
	[DllImport("kernel32.dll", SetLastError = true)] static extern bool CloseHandle(IntPtr h);
	// Returns the exit code, or -99 when it ran out of time and was stopped.
	public static int Run(string exe, string args, string dir, uint ms) {
		string name = "GameJamFilm" + System.Diagnostics.Process.GetCurrentProcess().Id;
		IntPtr desk = CreateDesktopW(name, IntPtr.Zero, IntPtr.Zero, 0, 0x10000000, IntPtr.Zero);
		if (desk == IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error(), "no hidden desktop, so nothing was started");
		try {
			Startup s = new Startup(); s.cb = Marshal.SizeOf(typeof(Startup)); s.desktop = "WinSta0\\" + name;
			Started p;
			// Below normal priority, and no console.
			if (!CreateProcessW(exe, new StringBuilder("\"" + exe + "\" " + args), IntPtr.Zero, IntPtr.Zero, false, 0x00004000 | 0x08000000, IntPtr.Zero, dir, ref s, out p))
				throw new Win32Exception(Marshal.GetLastWin32Error(), "could not start " + exe);
			try {
				if (WaitForSingleObject(p.process, ms) != 0) { TerminateProcess(p.process, 1); WaitForSingleObject(p.process, 5000); return -99; }
				int code; GetExitCodeProcess(p.process, out code); return code;
			} finally { CloseHandle(p.thread); CloseHandle(p.process); }
		} finally { CloseDesktop(desk); }
	}
}
"@

$Out = [IO.Path]::GetFullPath($Out)
New-Item -ItemType Directory -Force (Split-Path $Out) | Out-Null
$log = [IO.Path]::ChangeExtension($Out, ".log")
$cfg = Join-Path $Project "override.cfg"
if (Test-Path $cfg) { throw "$cfg already exists: another film is running there, or one was cut short. Look before removing it." }
$lines = @('[display]', 'window/size/viewport_width=1920', 'window/size/viewport_height=1080', 'window/stretch/mode="canvas_items"',
	"window/size/window_width_override=$Width", "window/size/window_height_override=$Height",
	'[editor]', 'movie_writer/video_quality=0.9')
if (-not $Smooth) { $lines += '[rendering]', 'anti_aliasing/quality/msaa_3d=0' }
$before = @{}
$clock = [Diagnostics.Stopwatch]::StartNew()
$code = -1
try {
	[IO.File]::WriteAllLines($cfg, $lines)
	foreach ($pair in (($Set -join ";") -split ";" | Where-Object { $_ })) {
		$k, $v = $pair -split "=", 2
		$before[$k] = [Environment]::GetEnvironmentVariable($k)
		[Environment]::SetEnvironmentVariable($k, $v)
	}
	$list = @("--path", $Project, "--resolution", "${Width}x$Height", "--audio-driver", "Dummy", "--fixed-fps", "$Fps", "--write-movie", $Out, "--log-file", $log) + $More + @("--script", $Script)
	$line = ($list | ForEach-Object { if ($_ -match "\s") { '"' + $_ + '"' } else { $_ } }) -join " "
	$code = [HiddenDesktop]::Run($Godot, $line, $Project, [uint32]($Limit * 1000))
} finally {
	Remove-Item $cfg -ErrorAction SilentlyContinue
	foreach ($k in $before.Keys) { [Environment]::SetEnvironmentVariable($k, $before[$k]) }
}
$took = [math]::Round($clock.Elapsed.TotalSeconds, 1)
$size = if (Test-Path $Out) { [math]::Round((Get-Item $Out).Length / 1MB, 1) } else { 0 }
if ($code -eq -99) { Write-Output "STOPPED after $Limit s" }
Write-Output "$(Split-Path $Out -Leaf): exit $code, $took s, $size MB"
if (Test-Path $log) { Select-String -Path $log -Pattern "ERROR|Vulkan|OpenGL|D3D12|start_frame|Done recording|frames" | Select-Object -First 15 | ForEach-Object { $_.Line } }
if ($code -ne 0 -or $size -eq 0) { exit 1 }
