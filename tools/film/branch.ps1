<#
The usual way to film: takes a branch from GitHub, films it on this PC's graphics card, and puts the clip in builds\film\watch.
Nothing shows on the desktop in use (see pc.ps1) and the folder the game is played from is left alone.

  cd C:\GameJam\Jan27Gamejam
  git fetch -q origin main
  git show origin/main:tools/film/branch.ps1 | Set-Content builds\film\branch.ps1
  powershell -ExecutionPolicy Bypass -File builds\film\branch.ps1 -Branch claude/project-thread-xxxxxx -Script res://tools/film/smoke.gd -Name smoke -Set "W=before,cuts,after"

-Folder   the Godot project inside the branch, for the small ones such as armlab (default: the top)
-Name     what the clip is called; with -Small it is an .ogv, easier to send, instead of an .avi
-Set, -More, -Width, -Height, -Fps, -Smooth, -Limit, -Godot   go to pc.ps1
Two films at once wait for each other. Several shots in one film are quickest, because starting the game takes longest.
#>
param(
	[Parameter(Mandatory)][string]$Branch, [Parameter(Mandatory)][string]$Script, [Parameter(Mandatory)][string]$Name,
	[string]$Folder = ".", [string[]]$Set = @(), [string[]]$More = @(),
	[int]$Width = 1280, [int]$Height = 720, [int]$Fps = 30, [int]$Limit = 600,
	[switch]$Small, [switch]$Smooth, [string]$Godot = $env:GODOT,
	[string]$Repo = "C:\GameJam\Jan27Gamejam"
)
$ErrorActionPreference = "Stop"
function Git { # git talks on the error stream even when all is well, so go by its exit code
	$old = $ErrorActionPreference; $ErrorActionPreference = "Continue"
	$said = & git.exe -C $Repo @args 2>&1 | ForEach-Object { "$_" }
	$ErrorActionPreference = $old
	if ($LASTEXITCODE -ne 0) { throw "git $args : $said" }
	$said
}
if (-not $Godot) {
	# The same Godot the game is played with.
	$bat = Join-Path $Repo "Play demo.bat"
	if (Test-Path $bat) {
		$Godot = [regex]::Matches((Get-Content -Raw $bat), '[^"=\r\n]*godot[^"\r\n\\]*\.exe', "IgnoreCase") | ForEach-Object { [Environment]::ExpandEnvironmentVariables($_.Value.Trim()) } |
			Where-Object { $_ -notmatch "console" -and (Test-Path $_) } | Select-Object -First 1
	}
}
$film = Join-Path $Repo "builds\film"
$code = Join-Path $film ("src-" + ($Branch -replace "[^\w]+", "-"))
New-Item -ItemType Directory -Force $film, (Join-Path $film "watch"), (Join-Path $film "appdata") | Out-Null

$turn = New-Object Threading.Mutex($false, "GameJamFilm")
try { $mine = $turn.WaitOne(1200000) } catch [Threading.AbandonedMutexException] { $mine = $true }
if (-not $mine) { throw "Another film has been running for 20 minutes." }
try {
	$total = [Diagnostics.Stopwatch]::StartNew()
	Git fetch -q origin "+refs/heads/${Branch}:refs/remotes/origin/$Branch" "+refs/heads/main:refs/remotes/origin/main" | Out-Null
	if (Test-Path (Join-Path $code ".git")) { Git -C $code checkout -q --force --detach "origin/$Branch" | Out-Null }
	else { Git worktree add -q --detach $code "origin/$Branch" | Out-Null }
	$at = Git -C $code rev-parse --short HEAD
	$pc = Join-Path $film "pc.ps1"
	(Git show "origin/main:tools/film/pc.ps1") | Set-Content -Encoding UTF8 $pc

	# Films keep their own settings and records, away from the ones of the game being played.
	$env:APPDATA = Join-Path $film "appdata"
	$project = (Resolve-Path (Join-Path $code $Folder)).Path
	$out = Join-Path $film ("watch\" + $Name + $(if ($Small) { ".ogv" } else { ".avi" }))
	$stamp = Join-Path $project ".godot\filmed_at.txt"
	$had = if (Test-Path $stamp) { Get-Content $stamp } else { "" }
	& $pc -Project $project -Script $Script -Out $out -Import:($had -ne $at) -Set $Set -More $More -Width $Width -Height $Height -Fps $Fps -Limit $Limit -Smooth:$Smooth -Godot $Godot
	$ok = $?
	if ($ok) { Set-Content $stamp $at }
	Write-Output "$Branch at $at, $([math]::Round($total.Elapsed.TotalSeconds)) s in all: $out"
} finally { $turn.ReleaseMutex() }
