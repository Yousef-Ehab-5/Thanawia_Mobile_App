# Backs up the public schema of a Thanawia database and proves the backup can be
# restored, by restoring it into a throw-away database on this computer and
# comparing the number of rows in every table.
#
#   powershell -ExecutionPolicy Bypass -File tool\backup\backup_hosted_database.ps1
#
# It only READS the source. It asks for the database password and never writes it
# anywhere. The files go to private\backups\ (ignored by Git): they hold PERSONAL
# DATA, so do not copy them into the repository, e-mail or a shared folder.
#
# What is in the backup: every table of the public schema (all Thanawia records).
# What is not: Supabase sign-in accounts and passwords (the auth schema), and the
# photo files in Storage. Migrations 43 to 49 change neither.
#
# Needs: the PostgreSQL 18 client tools, and the local test PostgreSQL running on
# port 54399 (supabase\local-postgres\README.md). The connection address comes
# from supabase\.temp\pooler-url, written by `supabase link`.
param(
    [string]$SourceUrl,
    [string]$PgBin = 'C:\Program Files\PostgreSQL\18\bin',
    [int]$LocalPort = 54399,
    [switch]$NoPassword
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
Set-Location $root

function Stop-Backup($message) {
    Write-Host "BACKUP FAILED: $message" -ForegroundColor Red
    exit 1
}

if (-not $SourceUrl) {
    $file = Join-Path $root 'supabase\.temp\pooler-url'
    if (-not (Test-Path $file)) { Stop-Backup 'run "npx supabase@latest link --project-ref aqrbdpgqtdbzohkoyzbb" first, or pass -SourceUrl.' }
    $SourceUrl = (Get-Content $file -TotalCount 1).Trim()
}
if ($SourceUrl -match '://[^/@]*:[^/@]*@') { Stop-Backup 'do not put the password in the address; you are asked for it.' }

$folder = Join-Path $root 'private\backups'
New-Item -ItemType Directory -Force $folder | Out-Null
$stamp = Get-Date -Format 'yyyy-MM-dd-HHmmss'
$dump = Join-Path $folder "thanawia-public-$stamp.dump"
$countsFile = Join-Path $folder "thanawia-public-$stamp.counts.txt"
git check-ignore -q $dump
if ($LASTEXITCODE -ne 0) { Stop-Backup 'the backup folder is not ignored by Git; stopping before writing personal data.' }

# One row per table: name|rows.
$countSql = "select c.relname, (xpath('/row/c/text()', query_to_xml(format('select count(*) as c from public.%I', c.relname), false, true, '')))[1]::text from pg_class c where c.relnamespace = 'public'::regnamespace and c.relkind = 'r' order by 1"
$local = @('-w', '-h', '127.0.0.1', '-p', "$LocalPort", '-U', 'postgres')
$scratch = 'thanawia_backup_check'

try {
    if (-not $NoPassword) {
        $secure = Read-Host 'Database password (it is not shown or saved)' -AsSecureString
        $env:PGPASSWORD = (New-Object System.Net.NetworkCredential('', $secure)).Password
    }
    $env:PGCLIENTENCODING = 'UTF8'

    $before = & "$PgBin\psql.exe" -X -At -d $SourceUrl -c $countSql
    if ($LASTEXITCODE -ne 0) { Stop-Backup 'could not read the source database (password or address?).' }
    & "$PgBin\pg_dump.exe" -d $SourceUrl --schema=public --format=custom --file=$dump
    if ($LASTEXITCODE -ne 0) { Stop-Backup 'pg_dump did not finish.' }
    $after = & "$PgBin\psql.exe" -X -At -d $SourceUrl -c $countSql
    if ($LASTEXITCODE -ne 0) { Stop-Backup 'could not read the source database again.' }
    if (($before -join "`n") -ne ($after -join "`n")) { Stop-Backup 'rows changed while backing up; close the apps and run it again.' }
    Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue

    # The proof: restore into an empty local database and count again.
    & "$PgBin\psql.exe" -X -q @local -d postgres -c "drop database if exists $scratch with (force)" -c "create database $scratch"
    if ($LASTEXITCODE -ne 0) { Stop-Backup "the local test PostgreSQL on port $LocalPort is not running." }
    & "$PgBin\psql.exe" -X -q @local -d $scratch -v ON_ERROR_STOP=1 -f 'supabase\local-postgres\stubs.sql' | Out-Null
    if ($LASTEXITCODE -ne 0) { Stop-Backup 'could not prepare the local check database.' }
    $log = Join-Path $folder "thanawia-public-$stamp.restore.log"
    # Errors are expected here (sign-in accounts are not in the backup, so links
    # to them cannot be recreated); the row counts below are what is checked.
    Start-Process -FilePath "$PgBin\pg_restore.exe" -ArgumentList ($local + @('--no-owner', '-d', $scratch, "`"$dump`"")) -NoNewWindow -Wait -RedirectStandardError $log
    $restored = & "$PgBin\psql.exe" -X -At @local -d $scratch -c $countSql
    if (($restored -join "`n") -ne ($before -join "`n")) {
        Compare-Object $before $restored | Format-Table | Out-String | Write-Host
        Stop-Backup "the restored row counts differ. See $log"
    }
    $other = Select-String -Path $log -Pattern 'COPY failed|could not execute query.*COPY' -SimpleMatch:$false
    if ($other) { Stop-Backup "some rows did not restore. See $log" }

    $total = ($before | ForEach-Object { [int]($_ -split '\|')[1] } | Measure-Object -Sum).Sum
    $before | Set-Content -Encoding utf8 $countsFile
    $hash = (Get-FileHash -Algorithm SHA256 $dump).Hash
    Write-Host ''
    Write-Host 'BACKUP VERIFIED' -ForegroundColor Green
    Write-Host "  File    : $dump"
    Write-Host "  SHA-256 : $hash"
    Write-Host "  Restored: $($before.Count) tables, $total rows, same as the source."
}
finally {
    Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue
    Remove-Item Env:PGCLIENTENCODING -ErrorAction SilentlyContinue
    & "$PgBin\psql.exe" -X -q @local -d postgres -c "drop database if exists $scratch with (force)"
}
