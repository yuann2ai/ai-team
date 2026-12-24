<#
.SYNOPSIS
    Rotates the active Orca Antigravity account when usage meets or exceeds a threshold.

.DESCRIPTION
    Queries `orca account list --json`, checks the active Antigravity account's maximum
    weekly/bucket usage percentage, and switches to the lowest-usage eligible account
    below the threshold if needed.

    Orca does not report the Antigravity plan (Plus/Pro), so plans are read from a local
    JSON file (default: %LOCALAPPDATA%\agy-rotate\plans.json), e.g. {"user@example.com": "pro"}.
    Accounts listed as "pro" use -ProThreshold; all others use -Threshold.
    A limit window whose reset time has already passed counts as 0% (inactive accounts are not refreshed).
    When switching, an eligible Pro account is preferred over any other account.
#>
[CmdletBinding()]
param(
    [ValidateRange(0, 100)]
    [double]$Threshold = 80,

    [ValidateRange(0, 100)]
    [double]$ProThreshold = 90,

    [string]$PlansPath = (Join-Path $env:LOCALAPPDATA 'agy-rotate\plans.json'),

    [switch]$DryRun,

    [string]$LogPath = (Join-Path $env:LOCALAPPDATA 'agy-rotate\rotate.log'),

    [string]$InputJsonPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-Prop {
    param(
        $Object,
        [Parameter(Mandatory = $true)]
        [string]$Name
    )

    if ($null -eq $Object) {
        return $null
    }
    $prop = $Object.PSObject.Properties[$Name]
    if ($null -eq $prop) {
        return $null
    }
    return $prop.Value
}

function Read-AccountPlans {
    param([string]$Path)

    if ([string]::IsNullOrWhiteSpace($Path) -or -not (Test-Path -LiteralPath $Path)) {
        return $null
    }
    try {
        return (Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json)
    }
    catch {
        Write-Warning "plans file unreadable, using -Threshold for every account: $Path"
        return $null
    }
}

function Test-ProAccount {
    param([string]$Email)

    return (-not [string]::IsNullOrWhiteSpace($Email) -and (Get-Prop -Object $script:AccountPlans -Name $Email) -eq 'pro')
}

function Get-AccountThreshold {
    param([string]$Email)

    if (Test-ProAccount -Email $Email) {
        return $ProThreshold
    }
    return $Threshold
}

function Write-RotateLog {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,

        [Parameter(Mandatory = $true)]
        [string]$ActiveEmail,

        [Parameter(Mandatory = $true)]
        [string]$UsageText,

        [Parameter(Mandatory = $true)]
        [ValidateSet('ok', 'switch', 'dry-run', 'no-candidate', 'error')]
        [string]$Decision,

        [string]$Detail = ''
    )

    $timestamp = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ssK')
    $safeEmail = if ([string]::IsNullOrWhiteSpace($ActiveEmail)) { 'unknown' } else { $ActiveEmail }
    $line = "{0} | active={1} | usage={2} | threshold={3}% | decision={4}" -f $timestamp, $safeEmail, $UsageText, (Get-AccountThreshold -Email $ActiveEmail), $Decision
    if (-not [string]::IsNullOrWhiteSpace($Detail)) {
        $line = "$line | detail=$Detail"
    }

    $dir = Split-Path -Parent $Path
    if (-not [string]::IsNullOrWhiteSpace($dir) -and -not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }

    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::AppendAllText($Path, $line + [Environment]::NewLine, $utf8NoBom)
    return $line
}

function Get-OrcaCliCommand {
    if (-not [string]::IsNullOrWhiteSpace($env:ORCA_CLI_COMMAND)) {
        return $env:ORCA_CLI_COMMAND
    }
    return 'orca'
}

function Invoke-OrcaJson {
    param(
        [Parameter(Mandatory = $true)]
        [string]$CliCommand,

        [Parameter(Mandatory = $true)]
        [string[]]$Arguments
    )

    $prevPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $rawLines = & $CliCommand @Arguments 2>$null
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $prevPreference
    }

    if ($exitCode -ne 0) {
        throw "Orca CLI exited with code $exitCode for: $($Arguments -join ' ')"
    }

    $rawText = ($rawLines | Out-String).Trim()
    if ([string]::IsNullOrWhiteSpace($rawText)) {
        throw "Orca CLI returned empty output for: $($Arguments -join ' ')"
    }

    $parsed = $rawText | ConvertFrom-Json
    if ((Get-Prop -Object $parsed -Name 'ok') -ne $true) {
        throw "Orca CLI response ok != true for: $($Arguments -join ' ')"
    }

    return $parsed
}

function Get-WindowUsedPercent {
    param($Window)

    $pct = Get-Prop -Object $Window -Name 'usedPercent'
    if ($null -eq $pct) {
        return $null
    }
    $culture = [System.Globalization.CultureInfo]::InvariantCulture
    $style = [System.Globalization.NumberStyles]::Float
    [double]$num = 0
    if (-not [double]::TryParse([string]$pct, $style, $culture, [ref]$num)) {
        return $null
    }

    # Orca does not refresh inactive accounts, so a window whose reset time has passed is stale: count it as 0.
    [double]$resetsAt = 0
    if ([double]::TryParse([string](Get-Prop -Object $Window -Name 'resetsAt'), $style, $culture, [ref]$resetsAt)) {
        if ($resetsAt -gt 0 -and $resetsAt -le [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()) {
            return [double]0
        }
    }
    return $num
}

function Get-MaxUsedPercent {
    param($RateLimits)

    if ($null -eq $RateLimits) {
        return $null
    }

    $windows = @(Get-Prop -Object $RateLimits -Name 'weekly') + @(Get-Prop -Object $RateLimits -Name 'buckets')
    $max = $null
    foreach ($window in $windows) {
        $used = Get-WindowUsedPercent -Window $window
        if ($null -ne $used -and ($null -eq $max -or $used -gt $max)) {
            $max = $used
        }
    }
    return $max
}

function Find-ActiveAccountEntry {
    param(
        [Parameter(Mandatory = $true)]
        $Accounts,

        [string]$ActiveAccountId
    )

    $list = @($Accounts)
    if (-not [string]::IsNullOrWhiteSpace($ActiveAccountId)) {
        foreach ($entry in $list) {
            if ((Get-Prop -Object $entry -Name 'accountId') -eq $ActiveAccountId) {
                return $entry
            }
        }
    }

    foreach ($entry in $list) {
        if ((Get-Prop -Object $entry -Name 'active') -eq $true) {
            return $entry
        }
    }

    return $null
}

function Select-BestCandidate {
    param(
        [Parameter(Mandatory = $true)]
        $Accounts,

        [string]$ActiveAccountId
    )

    $best = $null
    foreach ($entry in @($Accounts)) {
        $acctId = [string](Get-Prop -Object $entry -Name 'accountId')
        if ([string]::IsNullOrWhiteSpace($acctId)) {
            continue
        }
        if (-not [string]::IsNullOrWhiteSpace($ActiveAccountId) -and $acctId -eq $ActiveAccountId) {
            continue
        }
        if ((Get-Prop -Object $entry -Name 'active') -eq $true -and [string]::IsNullOrWhiteSpace($ActiveAccountId)) {
            continue
        }

        $usage = Get-MaxUsedPercent -RateLimits (Get-Prop -Object $entry -Name 'rateLimits')
        if ($null -eq $usage) {
            continue
        }
        if ($usage -ge (Get-AccountThreshold -Email ([string](Get-Prop -Object $entry -Name 'email')))) {
            continue
        }

        # Free accounts lack the default worker model, so any eligible Pro account wins over them.
        $email = [string](Get-Prop -Object $entry -Name 'email')
        $isPro = Test-ProAccount -Email $email
        if ($null -eq $best -or ($isPro -and -not $best.IsPro) -or ($isPro -eq $best.IsPro -and $usage -lt $best.Usage)) {
            if ([string]::IsNullOrWhiteSpace($email)) {
                $email = 'unknown'
            }
            $best = [PSCustomObject]@{
                AccountId = $acctId
                Email     = $email
                Usage     = $usage
                IsPro     = $isPro
            }
        }
    }

    return $best
}

function Get-AccountListPayload {
    param(
        [Parameter(Mandatory = $true)]
        [string]$CliCommand,

        [string]$JsonPath
    )

    if (-not [string]::IsNullOrWhiteSpace($JsonPath)) {
        if (-not (Test-Path -LiteralPath $JsonPath)) {
            throw "InputJsonPath not found: $JsonPath"
        }
        $raw = Get-Content -LiteralPath $JsonPath -Raw -Encoding UTF8
        $parsed = $raw | ConvertFrom-Json
        if ((Get-Prop -Object $parsed -Name 'ok') -ne $true) {
            throw 'Input JSON ok != true'
        }
        return $parsed
    }

    return (Invoke-OrcaJson -CliCommand $CliCommand -Arguments @('account', 'list', '--json'))
}

$orcaCli = Get-OrcaCliCommand
$script:AccountPlans = Read-AccountPlans -Path $PlansPath

try {
    $listPayload = Get-AccountListPayload -CliCommand $orcaCli -JsonPath $InputJsonPath
}
catch {
    $msg = Write-RotateLog -Path $LogPath -ActiveEmail 'unknown' -UsageText 'unknown' -Decision 'error' -Detail 'account list failed'
    Write-Output $msg
    exit 1
}

$resultObj = Get-Prop -Object $listPayload -Name 'result'
$antigravityObj = Get-Prop -Object $resultObj -Name 'antigravity'
$rateLimitsObj = Get-Prop -Object $resultObj -Name 'rateLimits'
$antigravityAccounts = Get-Prop -Object $rateLimitsObj -Name 'antigravityAccounts'

if ($null -eq $antigravityObj -or $null -eq $antigravityAccounts -or @($antigravityAccounts).Count -eq 0) {
    $msg = Write-RotateLog -Path $LogPath -ActiveEmail 'unknown' -UsageText 'unknown' -Decision 'error' -Detail 'antigravity account data missing'
    Write-Output $msg
    exit 1
}

$activeAccountId = [string](Get-Prop -Object $antigravityObj -Name 'activeAccountId')
$activeEntry = Find-ActiveAccountEntry -Accounts $antigravityAccounts -ActiveAccountId $activeAccountId
if ($null -eq $activeEntry) {
    $msg = Write-RotateLog -Path $LogPath -ActiveEmail 'unknown' -UsageText 'unknown' -Decision 'error' -Detail 'active account not found'
    Write-Output $msg
    exit 1
}

if ([string]::IsNullOrWhiteSpace($activeAccountId)) {
    $activeAccountId = [string](Get-Prop -Object $activeEntry -Name 'accountId')
}

$activeEmail = [string](Get-Prop -Object $activeEntry -Name 'email')
if ([string]::IsNullOrWhiteSpace($activeEmail)) {
    $currentAccount = Get-Prop -Object $antigravityObj -Name 'currentAccount'
    $activeEmail = [string](Get-Prop -Object $currentAccount -Name 'email')
}
if ([string]::IsNullOrWhiteSpace($activeEmail)) {
    $activeEmail = 'unknown'
}

$activeUsage = Get-MaxUsedPercent -RateLimits (Get-Prop -Object $activeEntry -Name 'rateLimits')
if ($null -eq $activeUsage) {
    $msg = Write-RotateLog -Path $LogPath -ActiveEmail $activeEmail -UsageText 'null' -Decision 'error' -Detail 'active account usage unavailable'
    Write-Output $msg
    exit 1
}

$activeUsageText = "$activeUsage%"
$activeThreshold = Get-AccountThreshold -Email $activeEmail

if ($activeUsage -lt $activeThreshold) {
    $msg = Write-RotateLog -Path $LogPath -ActiveEmail $activeEmail -UsageText $activeUsageText -Decision 'ok' -Detail 'below threshold'
    Write-Output $msg
    exit 0
}

$candidate = Select-BestCandidate -Accounts $antigravityAccounts -ActiveAccountId $activeAccountId
if ($null -eq $candidate) {
    $warnText = '모든 계정이 임계값 이상'
    $msg = Write-RotateLog -Path $LogPath -ActiveEmail $activeEmail -UsageText $activeUsageText -Decision 'no-candidate' -Detail $warnText
    Write-Warning "${warnText} (active=${activeEmail}, usage=${activeUsageText}, threshold=${activeThreshold}%). 전환하지 않습니다."
    Write-Output $msg
    exit 2
}

if ($DryRun) {
    $detail = "would switch to $($candidate.Email) ($($candidate.Usage)%)"
    $msg = Write-RotateLog -Path $LogPath -ActiveEmail $activeEmail -UsageText $activeUsageText -Decision 'dry-run' -Detail $detail
    Write-Output "[DRY-RUN] Active account $activeEmail ($activeUsageText) >= $activeThreshold%. Would select $($candidate.Email) ($($candidate.Usage)%)."
    Write-Output $msg
    exit 0
}

try {
    $null = Invoke-OrcaJson -CliCommand $orcaCli -Arguments @('account', 'select', '--agent', 'antigravity', '--account', $candidate.AccountId, '--json')
    $verifyPayload = Invoke-OrcaJson -CliCommand $orcaCli -Arguments @('account', 'list', '--json')
}
catch {
    $msg = Write-RotateLog -Path $LogPath -ActiveEmail $activeEmail -UsageText $activeUsageText -Decision 'error' -Detail 'account select or verification failed'
    Write-Output $msg
    exit 1
}

$verifyResult = Get-Prop -Object $verifyPayload -Name 'result'
$verifyAg = Get-Prop -Object $verifyResult -Name 'antigravity'
$newActiveId = [string](Get-Prop -Object $verifyAg -Name 'activeAccountId')

if ($newActiveId -ne $candidate.AccountId) {
    $msg = Write-RotateLog -Path $LogPath -ActiveEmail $activeEmail -UsageText $activeUsageText -Decision 'error' -Detail "verification mismatch: active did not change to $($candidate.Email)"
    Write-Output $msg
    exit 1
}

$detail = "switched to $($candidate.Email) ($($candidate.Usage)%)"
$msg = Write-RotateLog -Path $LogPath -ActiveEmail $activeEmail -UsageText $activeUsageText -Decision 'switch' -Detail $detail
Write-Output $msg
exit 0
