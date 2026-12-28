#requires -Version 7.2
[CmdletBinding(SupportsShouldProcess)]
param(
    [switch]$Update,
    [switch]$Uninstall
)
$ErrorActionPreference = 'Stop'
if ($Update -and $Uninstall) { throw 'Cannot combine -Update and -Uninstall.' }
$root = if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $HOME '.codex' }
$files = [ordered]@{
    'agy-team'          = @('scripts/Invoke-Team.ps1', 'scripts/Invoke-Eco.ps1')
    'skills/agycli'     = @('skills/agycli/SKILL.md', 'skills/agycli/agents/openai.yaml')
    'skills/agycli-eco' = @('skills/agycli-eco/SKILL.md', 'skills/agycli-eco/agents/openai.yaml')
}

function Get-ManagedName([string]$Rel) {
    if ($Rel.EndsWith('.yaml')) { return 'agents/openai.yaml' }
    return Split-Path $Rel -Leaf
}

if ($Uninstall) {
    if (!$PSCmdlet.ShouldProcess($root, 'Uninstall agy-team, agycli and agycli-eco (preserving agy-team/runs)')) { return }
    foreach ($key in $files.Keys) {
        $dest = Join-Path $root $key
        if (!(Test-Path -LiteralPath $dest -PathType Container)) { continue }
        foreach ($rel in $files[$key]) {
            $target = Join-Path $dest (Get-ManagedName $rel)
            if (Test-Path -LiteralPath $target -PathType Leaf) {
                [IO.File]::Delete($target)
            }
        }
        $agentsDir = Join-Path $dest 'agents'
        if ((Test-Path -LiteralPath $agentsDir -PathType Container) -and !(Get-ChildItem -LiteralPath $agentsDir -Force)) {
            [IO.Directory]::Delete($agentsDir, $false)
        }
        if (!(Get-ChildItem -LiteralPath $dest -Force)) {
            [IO.Directory]::Delete($dest, $false)
            Write-Output "Removed $dest"
        } else {
            Write-Output "Preserved remaining files (e.g. runs/) in $dest"
        }
    }
    return
}

foreach ($key in $files.Keys) {
    $dest = Join-Path $root $key
    if (!$Update -and (Test-Path -LiteralPath $dest)) { throw "Already exists: $dest (use -Update to upgrade in place while preserving runs/)" }
    foreach ($rel in $files[$key]) {
        if (!(Test-Path -LiteralPath (Join-Path $PSScriptRoot $rel) -PathType Leaf)) { throw "Missing $rel" }
    }
}

$action = if ($Update) { 'Update agy-team, agycli and agycli-eco (preserving runs/)' } else { 'Install agy-team, agycli and agycli-eco' }
if (!$PSCmdlet.ShouldProcess($root, $action)) { return }
foreach ($key in $files.Keys) {
    $dest = Join-Path $root $key
    [void][IO.Directory]::CreateDirectory($dest)
    foreach ($rel in $files[$key]) {
        $target = Join-Path $dest (Get-ManagedName $rel)
        [void][IO.Directory]::CreateDirectory((Split-Path $target))
        [IO.File]::Copy((Join-Path $PSScriptRoot $rel), $target, [bool]$Update)
    }
    $verb = if ($Update) { 'Updated' } else { 'Installed' }
    Write-Output "$verb $dest"
}

$localAppData = if ($env:LOCALAPPDATA) { $env:LOCALAPPDATA } else { Join-Path $HOME 'AppData\Local' }
$agyBin = Join-Path $localAppData 'agy\bin\agy.exe'
$agyExists = $null
try {
    $agyExists = Test-Path -LiteralPath $agyBin -PathType Leaf -ErrorAction Stop
} catch {
    Write-Warning "Could not check Antigravity CLI at $agyBin ($($_.Exception.GetType().Name))."
}
if ($agyExists -eq $false) {
    Write-Warning "Antigravity CLI not found at $agyBin. Install and run 'agy login' before invoking the skills."
}
