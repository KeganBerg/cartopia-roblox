# Opens a test build in its own Studio window on Windows, frees the memory it takes while loading, and
# ends that one window (by its process id) when the time is up, or at once with -Stop.
#
#   powershell -ExecutionPolicy Bypass -File tools\studio\ownwindow.ps1 -Place <file.rbxl> -Minutes 14
#   powershell -ExecutionPolicy Bypass -File tools\studio\ownwindow.ps1 -Stop <pid>
#
# With -Shots <folder> it also saves a picture of that window (only that one, even when another covers
# it) every 2 seconds until it closes, named by the UTC time.
#
# Any Studio window that was open before is left alone: it only touches a process that was not there
# before and whose command line names the place file.
param([string]$Place, [int]$Minutes = 14, [int]$Stop = 0, [int]$Timer = 0, [string]$Shots, [int]$Film = 0)
$ErrorActionPreference = "Stop"
# pid|start time|place of a window we opened: a file for each, so threads never lose each other's.
function Get-Note([int]$id) { Join-Path $env:TEMP "claude-own-studio-$id.txt" }

function Get-Own([int]$id) {
	$note = Get-Note $id
	if (-not (Test-Path $note)) { return $null }
	$was = (Get-Content $note -Raw).Trim().Split("|")
	$p = Get-Process -Id $id -ErrorAction SilentlyContinue
	# (Windows hands old ids out again: the start time has to match too.)
	if ($p -and $was[0] -eq "$id" -and $was[1] -eq "$($p.StartTime.Ticks)") { return $p }
	return $null
}
if ($Film) {
	Add-Type -AssemblyName System.Drawing
	Add-Type -Namespace Own -Name Win -MemberDefinition '[DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr dc, uint f); [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, int[] r); [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();'
	[void][Own.Win]::SetProcessDPIAware()
	while ($p = Get-Own $Film) {
		$r = New-Object int[] 4
		if ($p.MainWindowHandle -ne 0 -and [Own.Win]::GetWindowRect($p.MainWindowHandle, $r) -and $r[2] -gt $r[0] + 200) {
			$b = New-Object Drawing.Bitmap ($r[2] - $r[0]), ($r[3] - $r[1])
			$g = [Drawing.Graphics]::FromImage($b)
			$dc = $g.GetHdc()
			[void][Own.Win]::PrintWindow($p.MainWindowHandle, $dc, 2) # 2: what the graphics card draws too
			$g.ReleaseHdc($dc)
			$b.Save((Join-Path $Shots ((Get-Date).ToUniversalTime().ToString("HHmmss") + ".jpg")), [Drawing.Imaging.ImageFormat]::Jpeg)
			$g.Dispose(); $b.Dispose()
		}
		Start-Sleep -Seconds 2
	}
	exit
}
if ($Timer) {
	Start-Sleep -Seconds ($Minutes * 60)
	$Stop = $Timer
}
if ($Stop) {
	$p = Get-Own $Stop
	if ($p) { Stop-Process -Id $p.Id -Force; Remove-Item (Get-Note $Stop) -ErrorAction SilentlyContinue; "closed our Studio $Stop" } else { "Studio $Stop is not ours or is already closed: nothing done" }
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
"$($own.Id)|$($own.StartTime.Ticks)|$Place" | Set-Content (Get-Note $own.Id)
Start-Process powershell -WindowStyle Hidden -ArgumentList "-ExecutionPolicy Bypass -File `"$PSCommandPath`" -Timer $($own.Id) -Minutes $Minutes"
if ($Shots) {
	$Shots = (New-Item -ItemType Directory -Force $Shots).FullName
	Start-Process powershell -WindowStyle Hidden -ArgumentList "-ExecutionPolicy Bypass -File `"$PSCommandPath`" -Film $($own.Id) -Shots `"$Shots`""
}
"our Studio is $($own.Id), it closes by itself in $Minutes minutes"
# Loading takes 13 to 17 GB and most of it is not used again: hand it back as it comes in (only while
# it loads: later the game being played needs it, and Studio's link to Claude dropped once).
Add-Type -Namespace Own -Name Mem -MemberDefinition '[DllImport("psapi.dll")] public static extern bool EmptyWorkingSet(IntPtr h);'
foreach ($k in 1..4) {
	Start-Sleep -Seconds 8
	$own.Refresh()
	if ($own.HasExited) { "our Studio closed"; exit 1 }
	$mb = [int]($own.WorkingSet64 / 1MB)
	[void][Own.Mem]::EmptyWorkingSet($own.Handle)
	$free = [int]((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1024)
	"trimmed from $mb MB, PC has $free MB free"
}
