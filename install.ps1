#requires -Version 7.2
[CmdletBinding(SupportsShouldProcess)]
param()
$ErrorActionPreference = 'Stop'
$root = Join-Path $HOME '.codex'
$files = [ordered]@{
    'agy-team' = @('scripts/Invoke-Team.ps1', 'scripts/Invoke-Eco.ps1')
    'skills/agycli' = @('skills/agycli/SKILL.md', 'skills/agycli/agents/openai.yaml')
    'skills/agycli-eco' = @('skills/agycli-eco/SKILL.md', 'skills/agycli-eco/agents/openai.yaml')
}
foreach ($key in $files.Keys) {
    $dest = Join-Path $root $key
    if (Test-Path -LiteralPath $dest) { throw "Already exists: $dest" }
    foreach ($rel in $files[$key]) {
        if (!(Test-Path -LiteralPath (Join-Path $PSScriptRoot $rel) -PathType Leaf)) { throw "Missing $rel" }
    }
}
if (!$PSCmdlet.ShouldProcess($root, 'Install agy-team, agycli and agycli-eco')) { return }
foreach ($key in $files.Keys) {
    $dest = Join-Path $root $key
    [void](New-Item -ItemType Directory -Path $dest)
    foreach ($rel in $files[$key]) {
        $name = if ($rel.EndsWith('.yaml')) { 'agents/openai.yaml' } else { Split-Path $rel -Leaf }
        $target = Join-Path $dest $name
        [void][IO.Directory]::CreateDirectory((Split-Path $target))
        [IO.File]::Copy((Join-Path $PSScriptRoot $rel), $target, $false)
    }
    Write-Output "Installed $dest"
}
