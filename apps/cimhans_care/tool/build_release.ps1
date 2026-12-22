# Release build of CIMHANS Care for staging or production (Windows PowerShell).
#
# Runs the branding check first: a release build is impossible while the official CIMHANS logo
# files are missing (decision D1). Developer tools are not compiled into staging or prod builds.
#
# Usage, from apps/cimhans_care:  tool/build_release.ps1 -Target web -Environment staging
param(
    [Parameter(Mandatory = $true)][ValidateSet('web', 'apk', 'appbundle', 'ipa')][string]$Target,
    [Parameter(Mandatory = $true)][ValidateSet('staging', 'prod')][string]$Environment
)
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

dart run tool/check_branding.dart
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$arguments = @('build', $Target, '--release', "--dart-define-from-file=config/$Environment.json")
if ($Target -eq 'web') {
    # Serve CanvasKit from the app's own origin, never from a Google CDN (web/flutter_bootstrap.js).
    $arguments += '--no-web-resources-cdn'
} else {
    # Android product flavors exist. iOS needs dev/staging/prod schemes created in Xcode on macOS
    # first (docs/08-milestones.md, B1); until then an ipa build stops here with Flutter's message.
    $arguments += @('--flavor', $Environment)
}
flutter @arguments
exit $LASTEXITCODE
