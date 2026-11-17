#!/bin/bash
set -euo pipefail

MODE="${1:-run}"
case "$MODE" in
    run|--debug|--logs|--telemetry|--verify) ;;
    *)
        echo "usage: $0 [run|--debug|--logs|--telemetry|--verify]" >&2
        exit 2
        ;;
esac

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DERIVED_DATA="$ROOT_DIR/DerivedData"
APP_BUNDLE="$DERIVED_DATA/Build/Products/Debug/Amphora.app"
APP_BINARY="$APP_BUNDLE/Contents/MacOS/Amphora"

pkill -x Amphora >/dev/null 2>&1 || true

xcodebuild -project "$ROOT_DIR/Amphora.xcodeproj" -scheme Amphora \
    -configuration Debug -destination 'platform=macOS,arch=arm64' \
    -derivedDataPath "$DERIVED_DATA" build

case "$MODE" in
    run)
        /usr/bin/open "$APP_BUNDLE"
        ;;
    --debug)
        lldb -- "$APP_BINARY"
        ;;
    --logs)
        /usr/bin/open "$APP_BUNDLE"
        /usr/bin/log stream --info --style compact --predicate 'process == "Amphora"'
        ;;
    --telemetry)
        /usr/bin/open "$APP_BUNDLE"
        /usr/bin/log stream --info --style compact --predicate 'subsystem == "io.github.louisboii747.Amphora"'
        ;;
    --verify)
        /usr/bin/open "$APP_BUNDLE"
        sleep 1
        pgrep -x Amphora >/dev/null
        ;;
esac
