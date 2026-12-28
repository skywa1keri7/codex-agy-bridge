#requires -Version 7.2
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$team = Join-Path $root 'scripts/Invoke-Team.ps1'
$eco = Join-Path $root 'scripts/Invoke-Eco.ps1'
$installer = Join-Path $root 'install.ps1'

function Assert-Throws([scriptblock]$Action, [string]$Pattern, [string]$Label) {
    $threw = $false
    try {
        & $Action | Out-Null
    } catch {
        $threw = $true
        if ($_.Exception.Message -notmatch $Pattern) {
            throw "[$Label] Unexpected error: $($_.Exception.Message) (expected /$Pattern/)"
        }
    }
    if (!$threw) { throw "[$Label] Expected throw matching /$Pattern/ but succeeded" }
}

# Role & Eco DryRun checks
$jobs = @(& $team -Neon a -Hydrogen b -Helium c -DryRun)
if ($jobs.Count -ne 3) { throw 'Expected three roles' }
if ((& $eco -Task test -DryRun) -notmatch 'neon-medium') { throw 'Expected Neon Medium' }
if ((& $eco -Task test -Deep -DryRun) -notmatch 'neon-high') { throw 'Expected Neon High' }
if ((& $eco -Task test -Role Helium -DryRun) -notmatch 'gemini-helium-low') { throw 'Expected Helium' }
if ((& $eco -Task test -Role Hydrogen -Full -DryRun) -notmatch 'gemini-4-hydrogen-low') { throw 'Expected Hydrogen' }
if (('A1 B2' | & $eco -Task 'dedup' -DryRun) -notmatch 'neon-medium') { throw 'Expected piped Eco DryRun' }

# Parameter guard checks
Assert-Throws { & $team -DryRun } '1 to 3 roles' '0-roles'
Assert-Throws { & $team -Neon a -Helium b -Hydrogen c -Sonnet d -DryRun } '1 to 3 roles' '4-roles'
Assert-Throws { & $team -Neon '   ' -DryRun } 'Empty task' 'empty-task'
Assert-Throws { & $team -Helium a -Deep -DryRun } '-Deep requires a Neon task' 'deep-mismatch'
Assert-Throws { & $team -Neon a -Context ('x' * 24600) -DryRun } 'Input too long' 'oversized'
Assert-Throws { & $team -Report 'not-a-run-id' } 'ValidatePattern|validation|not-a-run-id' 'invalid-report-id'

# DLP positives (must block with category, never echoing secret)
$dlpPositives = [ordered]@{
    'credential-assignment' = 'api_key=fake'
    'json-api-key'          = '{"api_key": "fake123456"}'
    'bearer-token'          = 'Authorization: Bearer abcdef123456+/='
    'sk-live'               = 'sk_live_1234567890abcdef12'
    'jwt'                   = 'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.abcDEF1234567890'
    'unix-home-path'        = '/home/alice/project/log.txt'
    'email'                 = 'contact alice@example.com for access'
}
foreach ($name in $dlpPositives.Keys) {
    Assert-Throws { & $team -Neon a -Context $dlpPositives[$name] -DryRun } '^Possible secret or personal data \([^)]+\)\.' "dlp-pos-$name"
}

# DLP anti-false-positives (must pass DryRun)
$safeSamples = @(
    'react@18.2.0',
    'actions/checkout@v4.1',
    'codex-agy-bridge@latest',
    'password: string',
    'password = None',
    '{"api_key": ""}'
)
foreach ($sample in $safeSamples) {
    $out = @(& $team -Neon a -Context $sample -DryRun)
    if ($out.Count -ne 1) { throw "Expected safe sample to pass DryRun: $sample" }
}

# Clean temp copy for -Report latest without runs/ and isolated install.ps1 lifecycle checks
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("codex-agy-smoke-" + [guid]::NewGuid().ToString('N').Substring(0,8))
$oldCodexHome = $env:CODEX_HOME
try {
    $teamCopyDir = Join-Path $tmp 'team-copy'
    [void][IO.Directory]::CreateDirectory($teamCopyDir)
    [IO.File]::Copy($team, (Join-Path $teamCopyDir 'Invoke-Team.ps1'), $false)
    Assert-Throws { & (Join-Path $teamCopyDir 'Invoke-Team.ps1') -Report latest } 'No team runs yet\.' 'report-empty-dir'

    $fakeCodex = Join-Path $tmp 'codex-home'
    $env:CODEX_HOME = $fakeCodex
    & $installer -WhatIf | Out-Null
    if (Test-Path -LiteralPath $fakeCodex) { throw '-WhatIf must not create CODEX_HOME' }

    & $installer | Out-Null
    Assert-Throws { & $installer } 'Already exists' 'duplicate-install'

    $runsDir = Join-Path $fakeCodex 'agy-team/runs'
    [void][IO.Directory]::CreateDirectory($runsDir)
    $keepFile = Join-Path $runsDir '0123456789abcdef.json'
    [IO.File]::WriteAllText($keepFile, '{"run":"0123456789abcdef"}')

    & $installer -Update | Out-Null
    if (!(Test-Path -LiteralPath $keepFile -PathType Leaf)) { throw '-Update must preserve runs/' }

    & $installer -Uninstall | Out-Null
    if (Test-Path -LiteralPath (Join-Path $fakeCodex 'agy-team/Invoke-Team.ps1')) { throw '-Uninstall must remove Invoke-Team.ps1' }
    if (!(Test-Path -LiteralPath $keepFile -PathType Leaf)) { throw '-Uninstall must preserve runs/' }
} finally {
    if ($null -eq $oldCodexHome) { Remove-Item Env:CODEX_HOME -ErrorAction SilentlyContinue } else { $env:CODEX_HOME = $oldCodexHome }
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
}

'Offline checks passed.'
