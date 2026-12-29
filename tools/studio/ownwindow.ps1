# Opens a test build in its own Studio window on Windows, frees the memory it takes while loading, and
# ends that one window (by its process id) when the time is up, or at once with -Stop.
#
#   powershell -ExecutionPolicy Bypass -File tools\studio\ownwindow.ps1 -Place <file.rbxl> -Minutes 14
#   powershell -ExecutionPolicy Bypass -File tools\studio\ownwindow.ps1 -Stop <pid>
#
# Any Studio window that was open before is left alone: it only touches a process that was not there
# before and whose command line names the place file.
param([string]$Place, [int]$Minutes = 14, [int]$Stop = 0, [int]$Timer = 0)
$ErrorActionPreference = "Stop"
$note = Join-Path $env:TEMP "claude-own-studio.txt" # pid|start time|place, of the window we opened

function Get-Own([int]$id) {
	if (-not (Test-Path $note)) { return $null }
	$was = (Get-Content $note -Raw).Trim().Split("|")
	$p = Get-Process -Id $id -ErrorAction SilentlyContinue
	# (Windows hands old ids out again: the start time has to match too.)
	if ($p -and $was[0] -eq "$id" -and $was[1] -eq "$($p.StartTime.Ticks)") { return $p }
	return $null
}
if ($Timer) {
	Start-Sleep -Seconds ($Minutes * 60)
	$Stop = $Timer
}
if ($Stop) {
	$p = Get-Own $Stop
	if ($p) { Stop-Process -Id $p.Id -Force; "closed our Studio $Stop" } else { "Studio $Stop is not ours or is already closed: nothing done" }
	exit
}
$Place = (Resolve-Path $Place).Path
$before = @(Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue | ForEach-Object { $_.Id })
$exe = Get-ChildItem "$env:LOCALAPPDATA\Roblox\Versions\*\RobloxStudioBeta.exe" | Sort-Object LastWriteTime | Select-Object -Last 1
Start-Process -FilePath $exe.FullName -ArgumentList "`"$Place`""
$own = $null
foreach ($k in 1..40) {
	Start-Sleep -Seconds 1
	$c = Get-CimInstance Win32_Process -Filter "Name='RobloxStudioBeta.exe'" | Where-Object { $before -notcontains [int]$_.ProcessId -and $_.CommandLine -like "*$([IO.Path]::GetFileName($Place))*" } | Select-Object -First 1
	if ($c) { $own = Get-Process -Id $c.ProcessId -ErrorAction SilentlyContinue }
	if ($own) { break }
}
if (-not $own) { "no new Studio window with that place was found: close it by hand"; exit 1 }
"$($own.Id)|$($own.StartTime.Ticks)|$Place" | Set-Content $note
Start-Process powershell -WindowStyle Hidden -ArgumentList "-ExecutionPolicy Bypass -File `"$PSCommandPath`" -Timer $($own.Id) -Minutes $Minutes"
"our Studio is $($own.Id), it closes by itself in $Minutes minutes"
# Loading takes 13 to 17 GB and most of it is not used again: hand it back as it comes in.
Add-Type -Namespace Own -Name Mem -MemberDefinition '[DllImport("psapi.dll")] public static extern bool EmptyWorkingSet(IntPtr h);'
foreach ($k in 1..8) {
	Start-Sleep -Seconds 8
	$own.Refresh()
	if ($own.HasExited) { "our Studio closed"; exit 1 }
	$mb = [int]($own.WorkingSet64 / 1MB)
	[void][Own.Mem]::EmptyWorkingSet($own.Handle)
	$free = [int]((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1024)
	"trimmed from $mb MB, PC has $free MB free"
}
