# Unattended usage refresh, run by the Windows Task Scheduler task
# "ai-agent-usage-refresh" (see README, "Scheduled refresh").
# Safe to run by hand at any time. The macOS counterpart is refresh.sh.
#
# A full rescan -- no --current-month -- is deliberate. ingest.py merges rather
# than overwrites, so a rescan cannot shrink the monthly files, and it needs no
# knowledge of where a month boundary falls: a run on the 2nd still captures the
# tail of the previous month, which --current-month would silently skip.
#
# py.exe rather than a PATH lookup or C:\Python313\python.exe: Task Scheduler
# starts with a minimal environment, and the launcher does not move when Python
# is upgraded to the next minor version.
#
# scripts\jobs.py is NOT run here. It inventories launchd agents (/bin/launchctl,
# ~/Library/LaunchAgents, plistlib) and only works on macOS, so jobs.html is not
# regenerated on this machine and is not a liveness signal for this job. The log
# below plus the task's LastRunTime/LastTaskResult are.

Set-Location (Split-Path $PSScriptRoot -Parent)

$Python  = 'C:\Windows\py.exe'
$LogDir  = Join-Path $env:LOCALAPPDATA 'ai-agent-usage'
$Log     = Join-Path $LogDir 'refresh.log'
$KeepLines = 500

if (-not (Test-Path $LogDir)) {
    New-Item -ItemType Directory -Path $LogDir -Force | Out-Null
}

Add-Content -Path $Log -Encoding utf8 -Value @"

===== $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss K') =====
"@

# 'Continue' rather than 'Stop': under PowerShell 5.1, 2>&1 on a native exe wraps
# each stderr line in an ErrorRecord and flips $?, so a single harmless warning
# would abort the run before anything got logged. $LASTEXITCODE is the real
# success signal, and it is what Task Scheduler reports as LastTaskResult.
$ErrorActionPreference = 'Continue'

$output = & $Python -3 'scripts\ingest.py' 2>&1 | Out-String
$code = $LASTEXITCODE

Add-Content -Path $Log -Encoding utf8 -Value $output.TrimEnd()
if ($code -ne 0) {
    Add-Content -Path $Log -Encoding utf8 -Value "ingest.py exited $code"
}

# Keep the log from growing without bound. launchd had no rotation either, but
# nothing here rotates it for us.
try {
    $lines = Get-Content -Path $Log -ErrorAction Stop
    if ($lines.Count -gt $KeepLines) {
        $lines | Select-Object -Last $KeepLines | Set-Content -Path $Log -Encoding utf8
    }
} catch {}

exit $code
