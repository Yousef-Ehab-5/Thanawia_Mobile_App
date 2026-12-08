<#
.SYNOPSIS
  Sets a new password for ONE existing development account, through Supabase's
  Auth Admin API, then proves the account can sign in with it.

  For a test account whose mailbox cannot receive a reset email. The user ID,
  profile, roles and data are not touched: only the password is sent.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File supabase\dev\set_account_password.ps1 `
    -UserId 00000000-0000-0000-0000-000000000000 -Email someone@example.com

.NOTES
  You are asked for the project's SECRET key (Supabase dashboard, Project
  Settings, API keys) and for the new password. Both prompts are hidden. Neither
  is stored, printed or written to a file. Never paste the secret key into a
  chat, a file or the app (CLAUDE.md, hard rule 6).
  Development project only.
#>
param(
  [Parameter(Mandatory = $true)] [guid]$UserId,
  [Parameter(Mandatory = $true)] [string]$Email,
  [string]$EnvFile = (Join-Path $PSScriptRoot '..\..\env\development.json')
)

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
# Supabase refuses a secret key from anything that looks like a browser, and
# Windows PowerShell's default name does.
$agent = 'thanawia-dev-script'

$config = Get-Content $EnvFile -Raw | ConvertFrom-Json
$url = $config.SUPABASE_URL.TrimEnd('/')
$publishable = $config.SUPABASE_PUBLISHABLE_KEY
$hostName = ([Uri]$url).Host
if ($config.APP_ENV -ne 'development' -or
    $hostName -notin @('aqrbdpgqtdbzohkoyzbb.supabase.co', '127.0.0.1')) {
  throw 'This script runs against the development project only. Nothing was changed.'
}

function ConvertTo-Plain([Security.SecureString]$value) {
  (New-Object Net.NetworkCredential('', $value)).Password
}

$secret = ConvertTo-Plain (Read-Host 'Project SECRET key (hidden)' -AsSecureString)
$admin = @{ apikey = $secret; Authorization = "Bearer $secret" }
$userUrl = "$url/auth/v1/admin/users/$UserId"

# 1. The account must exist and be the one you mean.
$before = Invoke-RestMethod -Method Get -Uri $userUrl -Headers $admin -UserAgent $agent
if ($before.email -ne $Email.ToLowerInvariant()) {
  throw 'That user ID does not belong to that email. Nothing was changed.'
}
Write-Host "Account found: $($before.id)"

# 2. The new password, typed twice.
$first = ConvertTo-Plain (Read-Host 'New password (hidden)' -AsSecureString)
$second = ConvertTo-Plain (Read-Host 'Repeat the new password (hidden)' -AsSecureString)
if ($first -cne $second) { throw 'The two passwords are not the same. Nothing was changed.' }
if ($first.Length -lt 8 -or $first -notmatch '[A-Za-z]' -or $first -notmatch '[0-9]') {
  throw 'Use at least 8 characters with letters and numbers. Nothing was changed.'
}

# 3. Only the password is sent.
$body = [Text.Encoding]::UTF8.GetBytes((@{ password = $first } | ConvertTo-Json))
$after = Invoke-RestMethod -Method Put -Uri $userUrl -Headers $admin -UserAgent $agent `
  -ContentType 'application/json; charset=utf-8' -Body $body
if ($after.id -ne $before.id) { throw 'Unexpected answer from the server.' }
Write-Host 'Password changed.'

# 4. Sign in as the dashboard does, check the access, sign out again.
$body = [Text.Encoding]::UTF8.GetBytes((@{ email = $before.email; password = $first } | ConvertTo-Json))
$session = Invoke-RestMethod -Method Post -Uri "$url/auth/v1/token?grant_type=password" `
  -Headers @{ apikey = $publishable } -UserAgent $agent `
  -ContentType 'application/json; charset=utf-8' -Body $body
if ($session.user.id -ne $before.id) { throw 'Signed in as a different account.' }
Write-Host "Sign-in works. Same user ID: $($session.user.id)"

$asUser = @{ apikey = $publishable; Authorization = "Bearer $($session.access_token)" }
$grants = Invoke-RestMethod -Method Get -UserAgent $agent -Headers $asUser `
  -Uri "$url/rest/v1/role_grants?select=role,status,teacher_id,center_id&status=eq.active"
foreach ($g in @($grants)) {
  Write-Host "Active role: $($g.role) $($g.teacher_id)$($g.center_id)"
}

Invoke-RestMethod -Method Post -Uri "$url/auth/v1/logout?scope=local" -Headers $asUser `
  -UserAgent $agent | Out-Null
Write-Host 'Test session signed out. Done.'
$secret = $first = $second = $null
