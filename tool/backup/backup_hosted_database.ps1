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
# What is saved:
#   * every table of the public schema (all Thanawia records and the ticket
#     signing key), as a restorable dump;
#   * a copy of the photo files in Storage (both buckets are public);
#   * the fingerprints of supabase\checks\migrations_43_51_counts.sql, which
#     verify_hosted_upgrade.ps1 compares after the migrations.
# What is not: sign-in accounts and passwords (the auth schema). Migrations 43 to
# 51 change neither accounts nor files; the fingerprints prove it afterwards.
#
# Needs: the PostgreSQL 18 client tools, and the local test PostgreSQL running on
# port 54399 (supabase\local-postgres\README.md). The connection address comes
# from supabase\.temp\pooler-url, written by `supabase link`.
param(
    [string]$SourceUrl,
    [string]$PgBin = 'C:\Program Files\PostgreSQL\18\bin',
    [int]$LocalPort = 54399,
    [string]$StorageUrl,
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
if (-not $StorageUrl -and $SourceUrl -match 'postgres\.([a-z]{20})[:@]') { $StorageUrl = "https://$($Matches[1]).supabase.co" }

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
        $env:PGSSLMODE = 'require'
    }
    $env:PGCLIENTENCODING = 'UTF8'

    $before = & "$PgBin\psql.exe" -X -At -d $SourceUrl -c $countSql
    if ($LASTEXITCODE -ne 0) { Stop-Backup 'could not read the source database (password or address?).' }
    & "$PgBin\pg_dump.exe" -d $SourceUrl --schema=public --format=custom --file=$dump
    if ($LASTEXITCODE -ne 0) { Stop-Backup 'pg_dump did not finish.' }
    $after = & "$PgBin\psql.exe" -X -At -d $SourceUrl -c $countSql
    if ($LASTEXITCODE -ne 0) { Stop-Backup 'could not read the source database again.' }
    if (($before -join "`n") -ne ($after -join "`n")) { Stop-Backup 'rows changed while backing up; close the apps and run it again.' }
    $baseline = & "$PgBin\psql.exe" -X -At -d $SourceUrl -v ON_ERROR_STOP=1 -f 'supabase\checks\migrations_43_51_counts.sql'
    if ($LASTEXITCODE -ne 0) { Stop-Backup 'could not read the fingerprints.' }
    $files = @(& "$PgBin\psql.exe" -X -At -d $SourceUrl -v ON_ERROR_STOP=1 -c "select bucket_id, name, coalesce(metadata ->> 'size', '') from storage.objects where bucket_id in (select id from storage.buckets where public) order by 1, 2")
    if ($LASTEXITCODE -ne 0) { Stop-Backup 'could not list the stored files.' }
    Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue
    Remove-Item Env:PGSSLMODE -ErrorAction SilentlyContinue

    # The photo files, through their public addresses (no key needed).
    $photos = Join-Path $folder "thanawia-photos-$stamp"
    $copied = 0
    if ($files.Count -gt 0) {
        if (-not $StorageUrl) { Stop-Backup 'there are stored files but no storage address; pass -StorageUrl.' }
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $ProgressPreference = 'SilentlyContinue'
        foreach ($line in $files) {
            $bucket, $name, $size = $line -split '\|'
            $parts = @($name -split '/')
            # A file name comes from whoever uploaded it: never let it leave the folder.
            if ($parts | Where-Object { $_ -in '', '.', '..' -or $_ -match '[\\:*?"<>|]' }) { Stop-Backup "unexpected file name in storage: $bucket/$name" }
            $target = Join-Path $photos (@($bucket) + $parts -join '\')
            New-Item -ItemType Directory -Force (Split-Path $target) | Out-Null
            $address = "$($StorageUrl.TrimEnd('/'))/storage/v1/object/public/$bucket/" + (($parts | ForEach-Object { [uri]::EscapeDataString($_) }) -join '/')
            try { Invoke-WebRequest -UseBasicParsing -Uri $address -OutFile $target }
            catch { Stop-Backup "could not copy $bucket/$name" }
            if ($size -and (Get-Item -LiteralPath $target).Length -ne [long]$size) { Stop-Backup "$bucket/$name was copied incompletely." }
            $copied++
        }
    }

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
    $baselineFile = Join-Path $folder "thanawia-public-$stamp.baseline.txt"
    $baseline | Set-Content -Encoding utf8 $baselineFile
    $hash = (Get-FileHash -Algorithm SHA256 $dump).Hash
    Write-Host ''
    Write-Host 'BACKUP VERIFIED' -ForegroundColor Green
    Write-Host "  File    : $dump"
    Write-Host "  SHA-256 : $hash"
    Write-Host "  Restored: $($before.Count) tables, $total rows, same as the source."
    Write-Host "  Photos  : $copied of $($files.Count) files copied"
    Write-Host "  Baseline: $baselineFile"
}
finally {
    Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue
    Remove-Item Env:PGCLIENTENCODING -ErrorAction SilentlyContinue
    Remove-Item Env:PGSSLMODE -ErrorAction SilentlyContinue
    & "$PgBin\psql.exe" -X -q @local -d postgres -c "drop database if exists $scratch with (force)"
}
