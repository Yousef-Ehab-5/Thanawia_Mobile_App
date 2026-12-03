<#
.SYNOPSIS
  Builds Thanawia release artifacts for ONE environment, after checking that the
  configuration is safe, and scans the result for demo content.

.EXAMPLE
  powershell -File tool/build/build_release.ps1 -Environment development
  powershell -File tool/build/build_release.ps1 -Environment production -Target android-bundle

.NOTES
  Reads env/<Environment>.json (git-ignored; templates: env/*.example.json).
  Nothing is uploaded, deployed or published. Outputs stay in the build folders.
  A production build also needs android/key.properties (the upload key) for the
  Android targets; it stops without it instead of signing with the debug key.
#>
param(
  [Parameter(Mandatory = $true)]
  [ValidateSet('development', 'production')]
  [string]$Environment,

  [ValidateSet('android-apk', 'android-bundle', 'dashboards', 'all')]
  [string]$Target = 'all'
)

$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
Set-Location $root

$envFile = Join-Path $root "env\$Environment.json"
if (-not (Test-Path $envFile)) {
  throw "env\$Environment.json does not exist. Copy env\$Environment.example.json and fill it in (never commit it)."
}

# The same rules the apps apply at start-up (lib/core/app_environment.dart).
dart run tool/build/verify_env_file.dart $envFile
if ($LASTEXITCODE -ne 0) { throw "The configuration was refused. Nothing was built." }
$declared = (Get-Content $envFile -Raw | ConvertFrom-Json).APP_ENV
if ($declared -ne $Environment) {
  throw "env\$Environment.json declares APP_ENV=$declared. Nothing was built."
}

$wantAndroid = $Target -in @('android-apk', 'android-bundle', 'all')
if ($Environment -eq 'production' -and $wantAndroid -and -not (Test-Path (Join-Path $root 'android\key.properties'))) {
  throw "A production Android build needs android\key.properties (the upload key). It will not be signed with the debug key."
}

$defines = "--dart-define-from-file=$envFile"

# The Android identity: production is com.thanawia.app; a development-environment
# release build gets com.thanawia.app.dev (see android/app/build.gradle.kts), so it
# can never replace or share data with the real app. Set explicitly each time.
$env:THANAWIA_APP_ID_SUFFIX = if ($Environment -eq 'development') { '.dev' } else { '' }

if ($Target -in @('android-apk', 'all')) {
  flutter build apk --release $defines
  if ($LASTEXITCODE -ne 0) { throw 'flutter build apk failed' }
  python tool/release_scan/scan_demo_content.py build/app/outputs/flutter-apk/app-release.apk
  if ($LASTEXITCODE -ne 0) { throw 'The APK contains demo content.' }
}
if ($Target -in @('android-bundle', 'all')) {
  flutter build appbundle --release $defines
  if ($LASTEXITCODE -ne 0) { throw 'flutter build appbundle failed' }
}
if ($Target -in @('dashboards', 'all')) {
  foreach ($app in 'center_dashboard', 'teacher_dashboard', 'admin_dashboard') {
    Push-Location (Join-Path $root "apps\$app")
    try {
      flutter build web --release "--dart-define-from-file=$envFile"
      if ($LASTEXITCODE -ne 0) { throw "flutter build web failed for $app" }
      # Flutter's web build does not copy files whose name starts with an underscore,
      # so the Cloudflare Pages headers file is added to the build folder here.
      Copy-Item (Join-Path $root "apps\$app\deploy\_headers") (Join-Path (Get-Location) 'build\web\_headers') -Force
      python (Join-Path $root 'tool/release_scan/scan_demo_content.py') build/web
      if ($LASTEXITCODE -ne 0) { throw "$app contains demo content." }
    } finally { Pop-Location }
  }
}
Write-Host "Done: $Environment / $Target. Nothing was uploaded or deployed."
