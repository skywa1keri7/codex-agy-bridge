#requires -Version 7.2
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$Task,
    [string]$Context,
    [ValidateSet('Neon','Helium','Hydrogen')][string]$Role='Neon',
    [switch]$Deep,
    [switch]$Full,
    [switch]$DryRun
)
$ErrorActionPreference='Stop'
if ($Deep -and $Role -ne 'Neon') {throw 'Deep requires Neon.'}
$format=if ($Full) {'Return only the requested deliverable with all essential details. No commentary.'}
else {'Complete the work independently. Return only the conclusion, decisive evidence (item IDs if present) and material uncertainties. Stay within 350 characters. Follow any shorter exact format requested.'}
$argsForTeam=@{Context=$Context;Deep=$Deep;DryRun=$DryRun}
$argsForTeam[$Role]="$format`n$Task"
$raw=& (Join-Path $PSScriptRoot 'Invoke-Team.ps1') @argsForTeam
if ($DryRun) { $raw; return }
$r=$raw | ConvertFrom-Json -ErrorAction Stop
$job=$r.jobs[0]
if ($r.state -ne 'ok' -or $r.jobs.Count -ne 1 -or $job.role -ne $Role -or $job.state -ne 'ok' -or [string]::IsNullOrWhiteSpace($r.answers.$Role)) {
    throw "Eco failed ($($r.state) $($job.state)) run=$($r.run)"
}
$answer=$r.answers.$Role.Trim()
# Avoid forwarding a cut-off answer as complete.
if (!$Full -and $answer.Length -gt 650) {
    $answer=$answer.Substring(0,600) + "… [TRUNCATED: incomplete, verify before use]"
}
[ordered]@{run=$r.run;model=$job.model;answer=$answer} | ConvertTo-Json -Compress
