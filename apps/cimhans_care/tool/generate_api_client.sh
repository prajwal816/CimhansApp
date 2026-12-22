#!/usr/bin/env bash
# Regenerates packages/cimhans_api from contracts/openapi.json (macOS, Linux, Git Bash).
#
#   tool/generate_api_client.sh           write the generated client
#   tool/generate_api_client.sh --check   fail if the committed client is out of date (CI)
#
# Export the contract first when the backend changed: `npm run openapi:export` in backend/.
set -euo pipefail
cd "$(dirname "$0")/../../../packages/cimhans_api"
dart pub get
if [ "${1:-}" = "--check" ]; then
  dart run swagger_parser --check
else
  dart run swagger_parser
fi
