
Write-Host "========== SRN NETWORK DIAGNOSTIC ==========" -ForegroundColor Cyan

# Get network adapter info
$adapter = Get-NetAdapter | Where-Object {$_.Status -eq "Up"} | Select-Object -First 1
Write-Host "`n[Adapter]" -ForegroundColor Yellow
$adapter | Format-List Name, InterfaceDescription, Status

# IP configuration
Write-Host "`n[IP Configuration]" -ForegroundColor Yellow
ipconfig /all

# Check for APIPA (169.254.x.x)
$ip = (Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias $adapter.Name | Where-Object {$_.IPAddress -notlike "169.*"}).IPAddress
if (-not $ip) {
    Write-Host "❌ No valid IPv4 address (likely DHCP issue)" -ForegroundColor Red
} else {
    Write-Host "✅ Valid IP detected: $ip" -ForegroundColor Green
}

# DNS Servers
Write-Host "`n[DNS Servers]" -ForegroundColor Yellow
$dnsServers = Get-DnsClientServerAddress -InterfaceAlias $adapter.Name -AddressFamily IPv4
$dnsServers | Format-Table

# Test DNS server reachability
Write-Host "`n[DNS Server Connectivity Test]" -ForegroundColor Yellow
foreach ($dns in $dnsServers.ServerAddresses) {
    Write-Host "Testing DNS server $dns ..."
    if (Test-Connection -ComputerName $dns -Count 1 -Quiet) {
        Write-Host "✅ Reachable" -ForegroundColor Green
    } else {
        Write-Host "❌ NOT reachable" -ForegroundColor Red
    }
}

# External DNS test
Write-Host "`n[DNS Resolution - External]" -ForegroundColor Yellow
try {
    nslookup google.com | Out-Host
} catch {
    Write-Host "❌ Failed to resolve external DNS" -ForegroundColor Red
}

# Test Google DNS directly (bypass local DNS)
Write-Host "`n[DNS Bypass Test - 8.8.8.8]" -ForegroundColor Yellow
try {
    nslookup google.com 8.8.8.8 | Out-Host
} catch {
    Write-Host "❌ DNS bypass test failed" -ForegroundColor Red
}

# Ask for VPN hostname test
$vpnHost = Read-Host "`nEnter VPN hostname to test (or press Enter to skip)"
if ($vpnHost) {
    Write-Host "`n[VPN DNS Resolution Test]" -ForegroundColor Yellow
    nslookup $vpnHost | Out-Host
}

# Domain check
Write-Host "`n[Domain Information]" -ForegroundColor Yellow
$cs = Get-WmiObject Win32_ComputerSystem
Write-Host "Domain: $($cs.Domain)"
Write-Host "PartOfDomain: $($cs.PartOfDomain)"

# Domain controller discovery
if ($cs.PartOfDomain) {
    Write-Host "`n[Domain Controller Discovery]" -ForegroundColor Yellow
    try {
        nltest /dsgetdc:$($cs.Domain)
    } catch {
        Write-Host "❌ Failed to locate domain controller" -ForegroundColor Red
    }
}

# DNS suffix check
Write-Host "`n[DNS Suffix]" -ForegroundColor Yellow
Get-DnsClient | Where-Object {$_.InterfaceAlias -eq $adapter.Name} | Select-Object InterfaceAlias, ConnectionSpecificSuffix

# Basic connectivity test
Write-Host "`n[Basic Connectivity Test]" -ForegroundColor Yellow
if (Test-Connection -ComputerName 8.8.8.8 -Count 1 -Quiet) {
    Write-Host "✅ Internet reachable (ICMP)" -ForegroundColor Green
} else {
    Write-Host "❌ Cannot reach internet (ICMP blocked or routing issue)" -ForegroundColor Red
}

Write-Host "`n========== END OF TEST ==========" -ForegroundColor Cyan