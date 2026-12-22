#!/usr/bin/env bash
# Release build of CIMHANS Care for staging or production (macOS, Linux, Git Bash).
#
# Runs the branding check first: a release build is impossible while the official CIMHANS logo
# files are missing (decision D1). Developer tools are not compiled into staging or prod builds.
#
# Usage, from apps/cimhans_care:  tool/build_release.sh <web|apk|appbundle|ipa> <staging|prod>
set -euo pipefail
cd "$(dirname "$0")/.."

target="${1:-}"
environment="${2:-}"
case "$target" in web|apk|appbundle|ipa) ;; *)
  echo "usage: tool/build_release.sh <web|apk|appbundle|ipa> <staging|prod>" >&2; exit 64 ;;
esac
case "$environment" in staging|prod) ;; *)
  echo "usage: tool/build_release.sh <web|apk|appbundle|ipa> <staging|prod>" >&2; exit 64 ;;
esac

dart run tool/check_branding.dart

args=(build "$target" --release "--dart-define-from-file=config/$environment.json")
if [ "$target" = web ]; then
  # Serve CanvasKit from the app's own origin, never from a Google CDN (web/flutter_bootstrap.js).
  args+=(--no-web-resources-cdn)
else
  # Android product flavors exist. iOS needs dev/staging/prod schemes created in Xcode on macOS
  # first (docs/08-milestones.md, B1); until then an ipa build stops here with Flutter's message.
  args+=(--flavor "$environment")
fi
flutter "${args[@]}"
