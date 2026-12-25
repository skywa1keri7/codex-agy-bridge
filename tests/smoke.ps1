#requires -Version 7.2
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$team = Join-Path $root 'scripts/Invoke-Team.ps1'
$eco = Join-Path $root 'scripts/Invoke-Eco.ps1'
$jobs = @(& $team -Neon a -Hydrogen b -Helium c -DryRun)
if ($jobs.Count -ne 3) { throw 'Expected three roles' }
if ((& $eco -Task test -DryRun) -notmatch 'neon-medium') { throw 'Expected Neon Medium' }
if ((& $eco -Task test -Deep -DryRun) -notmatch 'neon-high') { throw 'Expected Neon High' }
try {
    & $team -Neon a -Context 'api_key=fake' -DryRun
    throw 'Sensitive input accepted'
} catch {
    if ($_.Exception.Message -notlike 'Possible secret*') { throw }
}
'Offline checks passed.'
