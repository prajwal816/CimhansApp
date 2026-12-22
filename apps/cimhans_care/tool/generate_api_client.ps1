# Regenerates packages/cimhans_api from contracts/openapi.json (Windows PowerShell).
#
#   tool/generate_api_client.ps1          write the generated client
#   tool/generate_api_client.ps1 -Check   fail if the committed client is out of date (CI)
#
# Export the contract first when the backend changed: `npm run openapi:export` in backend/.
param([switch]$Check)
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..\..\..\packages\cimhans_api')
dart pub get
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
if ($Check) {
    dart run swagger_parser --check
} else {
    dart run swagger_parser
}
exit $LASTEXITCODE
