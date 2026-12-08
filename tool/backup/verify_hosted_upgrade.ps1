# Read-only checks of a Thanawia database AFTER migrations 43 to 51.
#
#   powershell -ExecutionPolicy Bypass -File tool\backup\verify_hosted_upgrade.ps1
#
# 1. compares the fingerprints with the ones the backup saved before;
# 2. runs supabase\checks\migrations_43_51_after_check.sql;
# 3. asks the public API what a visitor may read (hosted only).
# It asks for the database password, never saves it, and changes nothing.
param(
    [string]$SourceUrl,
    [string]$PgBin = 'C:\Program Files\PostgreSQL\18\bin',
    [string]$Baseline,
    [switch]$NoPassword,
    [switch]$SkipApi
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
Set-Location $root

function Stop-Check($message) {
    Write-Host "CHECK FAILED: $message" -ForegroundColor Red
    exit 1
}

if (-not $SourceUrl) {
    $file = Join-Path $root 'supabase\.temp\pooler-url'
    if (-not (Test-Path $file)) { Stop-Check 'run "supabase link" first, or pass -SourceUrl.' }
    $SourceUrl = (Get-Content $file -TotalCount 1).Trim()
}
if ($SourceUrl -match '://[^/@]*:[^/@]*@') { Stop-Check 'do not put the password in the address; you are asked for it.' }
if (-not $Baseline) {
    $latest = Get-ChildItem (Join-Path $root 'private\backups\*.baseline.txt') -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -Last 1
    if (-not $latest) { Stop-Check 'no baseline in private\backups; the backup script writes it before the migrations.' }
    $Baseline = $latest.FullName
}

try {
    if (-not $NoPassword) {
        $secure = Read-Host 'Database password (it is not shown or saved)' -AsSecureString
        $env:PGPASSWORD = (New-Object System.Net.NetworkCredential('', $secure)).Password
        $env:PGSSLMODE = 'require'
    }
    $env:PGCLIENTENCODING = 'UTF8'
    $now = & "$PgBin\psql.exe" -X -At -d $SourceUrl -v ON_ERROR_STOP=1 -f 'supabase\checks\migrations_43_51_counts.sql'
    if ($LASTEXITCODE -ne 0) { Stop-Check 'could not read the fingerprints (password or address?).' }
    $checks = & "$PgBin\psql.exe" -X -At -d $SourceUrl -v ON_ERROR_STOP=1 -f 'supabase\checks\migrations_43_51_after_check.sql'
    if ($LASTEXITCODE -ne 0) { Stop-Check 'the after-check did not run: are all nine migrations applied?' }
}
finally {
    Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue
    Remove-Item Env:PGSSLMODE -ErrorAction SilentlyContinue
    Remove-Item Env:PGCLIENTENCODING -ErrorAction SilentlyContinue
}

$failed = 0
$was = @{}
foreach ($line in Get-Content -Encoding utf8 $Baseline) {
    $item, $value = $line -split '\|', 2
    $was[$item] = $value
}
Write-Host "Compared with $Baseline"
$same = 0
foreach ($line in $now) {
    $item, $value = $line -split '\|', 2
    if ($was[$item] -eq $value) { $same++ }
    elseif ($item -like 'may change:*') { Write-Host "  NOTE changed: $item (the expiry job or app use can do this)" -ForegroundColor Yellow }
    else { Write-Host "  FAIL changed: $item" -ForegroundColor Red; $failed++ }
}
Write-Host "  $same of $($now.Count) counts and fingerprints are the same"

foreach ($line in $checks) {
    $name, $ok = $line -split '\|', 2
    if ($ok -eq 't') { Write-Host "  ok   $name" }
    else { Write-Host "  FAIL $name" -ForegroundColor Red; $failed++ }
}

if (-not $SkipApi) {
    python 'supabase\checks\hosted_public_api_check.py'
    if ($LASTEXITCODE -ne 0) { $failed++ }
}

if ($failed -gt 0) { Stop-Check "$failed problem(s) above." }
Write-Host 'UPGRADE VERIFIED' -ForegroundColor Green
