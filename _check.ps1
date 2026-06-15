$files = @(
    (Join-Path $PSScriptRoot 'pet.ps1'),
    (Join-Path $PSScriptRoot 'hooks\cursor-pet-approve.ps1'),
    (Join-Path $PSScriptRoot 'hooks\cursor-pet-status.ps1')
)
foreach ($f in $files) {
    $errs = $null
    $null = [System.Management.Automation.PSParser]::Tokenize((Get-Content -Raw $f), [ref]$errs)
    if ($errs -and $errs.Count -gt 0) {
        $errs | ForEach-Object { "ERR [$f]: $($_.Message) @ line $($_.Token.StartLine)" }
    } else { "PARSE OK: $f" }
}
