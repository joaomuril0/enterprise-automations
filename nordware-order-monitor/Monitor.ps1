# Portfolio adaptation of V3.1; no production endpoints or credentials.
[CmdletBinding()]
param(
    [switch]$Demo,
    [string]$ConfigPath = (Join-Path $PSScriptRoot 'config.json')
)
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$nl = [Environment]::NewLine

function Get-OrderKey($order) {
    if (-not $order.Number -or -not $order.EcommerceName) { throw 'Missing order identity.' }
    return ('{0}:{1}' -f $order.EcommerceName, $order.Number)
}

function New-TrackedOrder($order) {
    [pscustomobject]@{
        Number = [string]$order.Number
        EcommerceName = [string]$order.EcommerceName
        Channel = [string]$order.Channel
        BplID = [string]$order.BplID
        PurchaseDate = [string]$order.PurchaseDate
        ImportedDate = [string]$order.ImportedDate
    }
}

function Get-Changes($current, $previous, [scriptblock]$confirm) {
    $next = @{}
    $new = @()
    $resolved = @()
    $pending = @()
    foreach ($key in $current.Keys) {
        $next[$key] = New-TrackedOrder $current[$key]
        if (-not $previous.ContainsKey($key)) { $new += $current[$key] }
    }
    foreach ($key in $previous.Keys) {
        if ($current.ContainsKey($key)) { continue }
        try {
            $order = & $confirm $previous[$key]
            if ($null -ne $order -and (Get-OrderKey $order) -eq $key -and
                [string]$order.StatusBahnReference -eq 'integrated') {
                $resolved += $order
                continue
            }
        } catch {
            # An unavailable or ambiguous lookup is NOT a confirmed integration.
        }
        $next[$key] = $previous[$key]
        $pending += $previous[$key]
    }
    [pscustomobject]@{ New = $new; Resolved = $resolved; Pending = $pending; Next = $next }
}

if ($Demo) {
    # Synthetic data: no credentials, network, email or persistent writes.
    $old = [pscustomobject]@{ Number='DEMO-001'; EcommerceName='Demo'; Channel='Example'; StatusBahnReference='error' }
    $still = [pscustomobject]@{ Number='DEMO-002'; EcommerceName='Demo'; StatusBahnReference='error' }
    $unknown = [pscustomobject]@{ Number='DEMO-003'; EcommerceName='Demo'; StatusBahnReference='error' }
    $fresh = [pscustomobject]@{ Number='DEMO-004'; EcommerceName='Demo'; StatusBahnReference='error' }
    $previous = @{ 'Demo:DEMO-001'=$old; 'Demo:DEMO-002'=$still; 'Demo:DEMO-003'=$unknown }
    $current = @{ 'Demo:DEMO-002'=$still; 'Demo:DEMO-004'=$fresh }
    $confirm = {
        param($order)
        if ($order.Number -eq 'DEMO-001') {
            [pscustomobject]@{ Number=$order.Number; EcommerceName=$order.EcommerceName; StatusBahnReference='integrated' }
        } else { throw 'Synthetic status lookup failure.' }
    }
    $changes = Get-Changes $current $previous $confirm
    if (@($changes.New).Count -ne 1 -or $changes.New[0].Number -ne 'DEMO-004' -or
        @($changes.Resolved).Count -ne 1 -or $changes.Resolved[0].Number -ne 'DEMO-001' -or
        @($changes.Pending).Count -ne 1 -or -not $changes.Next.ContainsKey('Demo:DEMO-003')) {
        throw 'Demo assertions failed.'
    }
    $repeat = Get-Changes $current $changes.Next $confirm
    if (@($repeat.New).Count -ne 0 -or @($repeat.Resolved).Count -ne 0) {
        throw 'Deduplication assertion failed.'
    }
    [pscustomobject]@{
        CurrentErrors = $current.Count
        NewErrors = ($changes.New.Number -join ', ')
        Integrated = ($changes.Resolved.Number -join ', ')
        PendingConfirmation = ($changes.Pending.Number -join ', ')
        RepeatAlerts = @($repeat.New).Count + @($repeat.Resolved).Count
    }
    return
}

# Live mode is an illustrative adapter for an authorized API with the documented
# response contract. Replace the placeholder routes in config.json.
$config = Get-Content -LiteralPath $ConfigPath -Raw | ConvertFrom-Json
foreach ($address in @($config.ApiBaseUrl, $config.TokenUrl)) {
    $uri = [uri]$address
    if (-not $uri.IsAbsoluteUri -or $uri.Scheme -ne 'https' -or $uri.Host.EndsWith('.invalid')) {
        throw 'Configure authorized HTTPS endpoints before live execution.'
    }
}
foreach ($route in @($config.OrdersPath, $config.LastErrorPath)) {
    if (-not $route -or $route -notmatch '^/[A-Za-z0-9_/-]+$') { throw 'Configure relative API routes.' }
}
if (-not $config.ClientId -or -not $config.Platform -or -not $config.SmtpServer) { throw 'Missing configuration.' }
$runtime = Join-Path $PSScriptRoot 'runtime'
New-Item -ItemType Directory -Path $runtime -Force | Out-Null
$tokenPath = Join-Path $runtime 'refresh_token.enc'
$statePath = Join-Path $runtime 'state.json'
$logPath = Join-Path $runtime 'monitor.log'

function Write-Log($message) {
    $line = '{0} - {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $message
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
    Write-Host $line
}
function Save-Atomic($path, $value) {
    $temp = "$path.tmp"
    Set-Content -LiteralPath $temp -Value $value -Encoding UTF8
    if (Test-Path -LiteralPath $path) {
        [IO.File]::Replace($temp, $path, "$path.bak")
        Remove-Item -LiteralPath "$path.bak" -Force -ErrorAction SilentlyContinue
    } else { [IO.File]::Move($temp, $path) }
}
function Invoke-Api($route, $query) {
    $pairs = @($query.GetEnumerator() | ForEach-Object {
        '{0}={1}' -f [uri]::EscapeDataString([string]$_.Key), [uri]::EscapeDataString([string]$_.Value)
    })
    $url = $config.ApiBaseUrl.TrimEnd('/') + $route + '?' + ($pairs -join '&')
    Invoke-RestMethod -Uri $url -Method Get -Headers $headers -TimeoutSec 20 -MaximumRedirection 0
}
function Get-ErrorOrders {
    $map = @{}
    $total = $null
    for ($page = 1; $page -le 200; $page++) {
        $response = Invoke-Api $config.OrdersPath @{
            from=$start; to=$end; status='Error'; currentPage=$page; perPage=10; ecommerceNames=$config.Platform
        }
        if ($null -eq $response.Total -or $null -eq $response.Items -or
            [int]$response.CurrentPage -ne $page -or [int]$response.PerPage -le 0) { throw 'Invalid list response.' }
        if ($null -eq $total) { $total = [int]$response.Total }
        if ($total -lt 0 -or $total -ne [int]$response.Total) { throw 'List changed during pagination.' }
        $items = @($response.Items | Where-Object { $null -ne $_ })
        if ($items.Count -eq 0 -and $map.Count -lt $total) { throw 'Unexpected empty page.' }
        foreach ($order in $items) {
            $key = Get-OrderKey $order
            if ($order.EcommerceName -ne $config.Platform -or $map.ContainsKey($key)) { throw 'Unexpected or duplicate order.' }
            $map[$key] = $order
        }
        if ($map.Count -eq $total) { return $map }
        if ($map.Count -gt $total) { throw 'Inconsistent list total.' }
    }
    throw 'Pagination limit reached; state preserved.'
}
function Get-OrderStatus($old) {
    $from = $windowStart
    foreach ($value in @($old.PurchaseDate, $old.ImportedDate)) {
        $date = [datetime]::MinValue
        if ($value -and [datetime]::TryParse([string]$value, [ref]$date) -and
            $date.Year -gt 2000 -and $date.Date -lt $from) { $from = $date.Date }
    }
    $response = Invoke-Api $config.OrdersPath @{
        from=$from.ToString('yyyy-MM-dd 00:00:00'); to=$end
        orderNumber=$old.Number; currentPage=1; perPage=10
    }
    if ($null -eq $response.Total -or $null -eq $response.Items -or
        [int]$response.CurrentPage -ne 1 -or [int]$response.PerPage -le 0) { throw 'Invalid status response.' }
    $items = @($response.Items | Where-Object { $null -ne $_ })
    if ([int]$response.Total -ne $items.Count) { throw 'Incomplete status response.' }
    $matches = @($items | Where-Object {
        [string]$_.Number -eq [string]$old.Number -and $_.EcommerceName -eq $old.EcommerceName
    })
    if ($matches.Count -ne 1 -or -not $matches[0].StatusBahnReference) { throw 'Status not confirmed.' }
    return $matches[0]
}

try {
    Write-Log 'Monitor V3.1 started.'
    $credentials = Import-Clixml (Join-Path $runtime 'email.xml')
    $recipients = @(Get-Content (Join-Path $runtime 'recipients.txt') | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    if (-not $recipients.Count) { throw 'No authorized recipients configured.' }
    $secure = (Get-Content -LiteralPath $tokenPath -Raw).Trim() | ConvertTo-SecureString
    $refresh = [Net.NetworkCredential]::new('', $secure).Password
    $auth = Invoke-RestMethod -Uri $config.TokenUrl -Method Post -ContentType 'application/x-www-form-urlencoded' -Body @{
        grant_type='refresh_token'; client_id=$config.ClientId; refresh_token=$refresh
    } -TimeoutSec 30 -MaximumRedirection 0
    if (-not $auth.access_token -or -not $auth.refresh_token) { throw 'Token renewal incomplete.' }
    Save-Atomic $tokenPath ($auth.refresh_token | ConvertTo-SecureString -AsPlainText -Force | ConvertFrom-SecureString)
    $headers = @{ Authorization="Bearer $($auth.access_token)"; Accept='application/json' }
    Write-Log 'Token renewed.'

    $today = (Get-Date).Date
    $windowStart = $today.AddMonths(-3)
    $start = $windowStart.ToString('yyyy-MM-dd 00:00:00')
    $end = $today.ToString('yyyy-MM-dd 23:59:59')
    $current = Get-ErrorOrders
    $previous = @{}
    if (Test-Path -LiteralPath $statePath) {
        $state = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
        if ($null -eq $state.PSObject.Properties['Orders'] -or $null -eq $state.Orders) { throw 'Invalid state.' }
        foreach ($order in $state.Orders) {
            $key = Get-OrderKey $order
            if ($previous.ContainsKey($key)) { throw 'Duplicate state identity.' }
            $previous[$key] = $order
        }
    }
    $changes = Get-Changes $current $previous { param($old) Get-OrderStatus $old }
    Write-Log "Current errors: $($current.Count); pending confirmation: $(@($changes.Pending).Count)."

    if ($changes.New.Count -or $changes.Resolved.Count) {
        $lines = @("Current errors: $($current.Count)", "New errors: $($changes.New.Count)", "Confirmed integrations: $($changes.Resolved.Count)")
        foreach ($order in $changes.New) {
            $lines += "NEW ERROR: $($order.Number) | channel: $($order.Channel) | branch: $($order.BplID)"
            try {
                $detail = Invoke-Api $config.LastErrorPath @{ number=$order.Number; ecommerceName=$order.EcommerceName }
                if ($detail.orderNumber -ne $order.Number -or $detail.ecommerceName -ne $order.EcommerceName) { throw 'Unexpected error identity.' }
                $lines += "Stage: $($detail.logType.name) | last error: $($detail.dateTime)"
                # Raw provider errors may contain personal or proprietary data.
                if ($config.IncludeRawError -eq $true) { $lines += [string]$detail.message }
                else { $lines += 'Raw error omitted; check the authorized integration console.' }
            } catch { $lines += 'Error detail unavailable.' }
        }
        foreach ($order in $changes.Resolved) {
            $lines += "INTEGRATED: $($order.Number) | channel: $($order.Channel)"
        }
        if ($current.Count -eq 0 -and $changes.Next.Count -eq 0) { $lines += 'All tracked errors have been resolved.' }
        # Legacy cmdlet, retained for PowerShell 5.1 illustration. Prefer a maintained mail client or provider API.
        $mail = @{
            From=$credentials.UserName; To=$recipients
            Subject="[Monitor] $($changes.New.Count) new | $($changes.Resolved.Count) integrated"
            Body=($lines -join $nl); SmtpServer=$config.SmtpServer; Port=[int]$config.SmtpPort
            UseSsl=$true; Credential=$credentials; Encoding='UTF8'; ErrorAction='Stop'
        }
        Send-MailMessage @mail
        Write-Log 'Notification submitted.'
    }
    # Commit alert state only after successful submission (or no changes).
    Save-Atomic $statePath (@{Orders=@($changes.Next.Values)} | ConvertTo-Json -Depth 5)
    Write-Log 'Monitor completed.'
} catch {
    # Do not log HTTP bodies or credentials.
    Write-Log "Monitoring failed: $($_.Exception.GetType().Name)."
    throw 'Monitoring failed; previous alert state retained where possible.'
}
