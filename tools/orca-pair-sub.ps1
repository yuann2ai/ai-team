# orca-pair-sub.ps1 - register a sub PC (paired Orca server) on this PC.
#
# Paste-friendly: copy this whole file into a PowerShell window on the PC that
# will command the sub (main or middle). Pasting only defines the function, so
# execution policy does not matter. Then run, for example:
#
#   Add-OrcaSub -Name work
#
# It asks for the pairing code (orca://pair?...) so the code does not end up in
# command history. A pairing code is tied to one commanding device, so create a
# NEW code on the sub PC for each commander (main and middle each need their own).

function Add-OrcaSub {
    param(
        [Parameter(Mandatory = $true)][string]$Name
    )

    if (-not (Get-Command orca -ErrorAction SilentlyContinue)) {
        Write-Host "[fail] 'orca' CLI not found. Open Orca once on this PC and try again." -ForegroundColor Red
        return
    }

    $existing = @(orca environment list 2>$null | ForEach-Object {
        $cols = ($_ -split '\s+') | Where-Object { $_ }
        if ($cols.Count -ge 2) { $cols[1] }
    })
    if ($existing -contains $Name) {
        Write-Host "[skip] '$Name' is already registered on this PC:" -ForegroundColor Yellow
        orca status --environment $Name
        Write-Host "To re-pair, first run: orca environment rm --environment $Name"
        return
    }

    $code = (Read-Host "Paste pairing code for '$Name' (orca://pair?...)").Trim()
    if ($code -notlike 'orca://pair?*') {
        Write-Host "[fail] That does not look like a pairing code (must start with orca://pair?)." -ForegroundColor Red
        return
    }

    orca environment add --name $Name --pairing-code $code
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[fail] orca environment add failed (exit $LASTEXITCODE)." -ForegroundColor Red
        return
    }

    Write-Host "`n[check] connection to '$Name':" -ForegroundColor Cyan
    orca status --environment $Name
    Write-Host "`n[check] servers paired with this PC:" -ForegroundColor Cyan
    orca environment list
}

Write-Host "Add-OrcaSub is ready. Example: Add-OrcaSub -Name work" -ForegroundColor Green
