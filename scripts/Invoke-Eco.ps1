#requires -Version 7.2
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$Task,
    [Parameter(ValueFromPipeline)][string]$Context,
    [ValidateSet('Neon','Helium','Hydrogen')][string]$Role='Neon',
    [switch]$Deep,
    [switch]$Full,
    [switch]$DryRun
)
begin {
    $ErrorActionPreference='Stop'
    $ctxParts = [Collections.Generic.List[string]]::new()
}
process {
    if ($PSBoundParameters.ContainsKey('Context') -and $null -ne $Context) {
        $ctxParts.Add($Context)
    }
}
end {
    $Context = if ($ctxParts.Count) { $ctxParts -join "`n" } else { '' }
    if ($Deep -and $Role -ne 'Neon') { throw 'Deep requires Neon.' }
    $argsForTeam = @{ Context=$Context; Deep=$Deep; DryRun=$DryRun }
    if ($Full) {
        $argsForTeam.MaxChars = 12000
        $argsForTeam[$Role] = "Return only the requested deliverable with all essential details. No commentary.`n$Task"
    } elseif ($Role -eq 'Neon') {
        $argsForTeam.Compact = $true
        $argsForTeam[$Role] = $Task
    } else {
        $argsForTeam[$Role] = "Keep output concise and strictly in the requested format.`n$Task"
    }
    $raw = & (Join-Path $PSScriptRoot 'Invoke-Team.ps1') @argsForTeam
    if ($DryRun) { $raw; return }
    $r = $raw | ConvertFrom-Json -ErrorAction Stop
    $job = if ($r.jobs -and $r.jobs.Count -gt 0) { $r.jobs[0] } else { $null }
    if ($r.state -ne 'ok' -or $r.jobs.Count -ne 1 -or !$job -or $job.role -ne $Role -or $job.state -ne 'ok' -or [string]::IsNullOrWhiteSpace($r.answers.$Role)) {
        $detail = @($r.state, $(if ($job) { $job.state })) | Where-Object { ![string]::IsNullOrWhiteSpace($_) }
        throw "Eco failed ($($detail -join ' ')) run=$($r.run)"
    }
    $answer = $r.answers.$Role.Trim()
    # Avoid forwarding a cut-off answer as complete, and avoid splitting UTF-16 surrogate pairs.
    if (!$Full -and $answer.Length -gt 650) {
        $cut = 600
        if ([char]::IsHighSurrogate($answer[$cut - 1])) { $cut-- }
        $answer = $answer.Substring(0, $cut) + "… [TRUNCATED: incomplete, verify before use]"
    }
    [ordered]@{run=$r.run;model=$job.model;answer=$answer} | ConvertTo-Json -Compress
}
