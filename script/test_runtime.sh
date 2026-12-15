#!/bin/bash
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
root="$HOME/Library/Application Support/io.github.louisboii747.Amphora/Runtimes"
mkdir -p "$root"
directory="$(mktemp -d "$root/probe.XXXXXX")"
trap 'rm -f "$directory/wine fixture" "$directory/failure" "$directory/slow"; rmdir "$directory"' EXIT
xcrun --sdk macosx clang -arch arm64 AmphoraUITests/RuntimeFixture.c -o "$directory/wine fixture"
codesign --verify --strict "$directory/wine fixture"
ln "$directory/wine fixture" "$directory/failure"
ln "$directory/wine fixture" "$directory/slow"
export TEST_RUNNER_AMPHORA_FIXTURE_DIR="$directory"
xcodebuild -project Amphora.xcodeproj -scheme Amphora -configuration Debug \
    -destination 'platform=macOS,arch=arm64' -derivedDataPath DerivedData "$@" test
