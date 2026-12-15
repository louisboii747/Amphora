# Wine Stable on Apple Silicon

## Local development sample

The [Gcenx macOS Wine build 11.0_1](https://github.com/Gcenx/macOS_Wine_builds/releases/tag/11.0_1) is a third-party package of Wine Stable 11.0. The revision suffix identifies the packaging. The [Homebrew cask metadata](https://formulae.brew.sh/api/cask/wine-stable.json) and [GitHub release metadata](https://api.github.com/repos/Gcenx/macOS_Wine_builds/releases/tags/11.0_1) agreed on the SHA-256. The cask's osx64 URL returned 404 during this check. GitHub listed [the macos-x64 archive](https://github.com/Gcenx/macOS_Wine_builds/releases/download/11.0_1/wine-stable-11.0_1-macos-x64.tar.xz) under asset ID 397814211. Homebrew was only a checksum reference.

```text
b50dc50ec7f41d58b115a6b685d4d1315ba3c797bd3aa0f49213f2703cb82388  wine-stable-11.0_1-macos-x64.tar.xz
```

Matching the pin establishes which bytes were tested. It does not authenticate a signing identity or guarantee safety. Review the release and digest independently before repeating this experiment. No Wine files belong in the repository or Amphora bundle.

[Wine's licence](https://github.com/wine-mirror/wine/blob/wine-11.0/LICENSE) is LGPL 2.1 or later. Before redistribution, preserve notices and licence texts, identify corresponding source including build changes and meet applicable source and relinking obligations. Inventory the wrapper, libraries, fonts, Mono, Gecko and other bundled files separately. Amphora's MIT licence covers none of those components. This experiment grants no distribution clearance.

## Host and execution boundary

The test host was an Apple M5 running macOS 27.2.1 (26B131) and Xcode 27.3 (27C47). The native shell reported arm64. `arch -x86_64 /usr/bin/uname -m` printed `x86_64`, confirming translated execution was already available. [Apple documents narrower Rosetta availability starting with macOS 28](https://support.apple.com/en-us/102527). Do not assume this build will remain usable there.

The ordinary Release app passed `codesign --verify --strict`. It was thin arm64, ad hoc signed with Hardened Runtime and get-task-allow, without a team. Its entitlements retained App Sandbox, user-selected read-only access and the single home-relative read-only Runtimes exception. There was no XCTest root exception. [Process children inherit the app sandbox](https://developer.apple.com/documentation/foundation/process). The scoped grant covers sibling libraries inside the tree but gives no general write permission. Translation does not expand those rights.

## Observed results on 15 December 2026

| Check | Result |
| :--- | :--- |
| Archive | SHA-256 matched before extraction. The complete 682 MiB Resources/wine tree was staged outside the repository, preserving bin, lib, share and symbolic links. |
| CPU and signing | Both bin/wine and lib/wine/x86_64-unix/ntdll.so were thin Intel x86_64 with ad hoc signatures that passed strict verification. The outer Wine Stable.app was unsigned. The tree includes i386-windows and x86_64-windows modules. Neither Windows architecture was exercised. |
| Terminal control | `wine --version` exited 0 with `wine-11.0`. The shell-only dyld trace showed the staged ntdll.so. |
| Ordinary Release | Settings > Wine Runtime > Choose Wine Executable selected the staged bin/wine. Check Version displayed **Version command completed** and **wine-11.0**. The existing selection, detector and FoundationProcessRunner path requires normal exit 0 for this result. |
| System policy | `spctl --status` reported assessments enabled. `spctl --assess --type execute -vv bin/wine` returned **rejected**. Neither the curl archive nor the staged executable had a quarantine attribute. No attributes were removed, signatures replaced or security settings changed. |

A comparison against the extracted tree matched 4,768 regular files by SHA-256 and 67 symbolic links by target. Every link resolved inside the staged directory. The launcher declares a macOS 10.15 minimum in LC_BUILD_VERSION. This says nothing about the minimum OS for the entire dependency tree.

The selected executable's SHA-256 was `bad3b6126b6612680e26302c0e0b7e56d6c7036eac9bf6313878bdd9039b003f`. Its direct load list from `otool -L` contained only libSystem. The dynamic load of ntdll.so explains why inspecting direct links alone is insufficient. That module references IOKit, CoreFoundation, CoreServices and libSystem. Only the shell control traced library loads. The ordinary app had sufficient access for this probe without environment overrides.

This local unquarantined launch provides no evidence of Gatekeeper acceptance for a fresh download. The failed assessment and lack of publisher identity block adopting this sample as a trusted automatic installation. Evaluate a signed, notarized distribution on clean machines. The result does not exercise wineserver, prefix writes, graphics, long-lived children, Windows programs, macOS 15 or a Mac without Rosetta.

## Native test results

The arm64 Release build succeeded with normal Xcode service access after the workspace sandbox blocked Swift macro expansion. The first Debug test run passed all 33 unit tests, skipped the opt-in Wine test and failed the window-close assertion in testMainWindowCanBeReopened. That test and the real Wine picker test both passed in a focused rerun. The final full run with TEST_RUNNER_AMPHORA_WINE_STABLE set passed 33 unit tests and all 7 UI tests, including the ARM64 fixture and real Wine, with no skips. The initial window failure remains unexplained.

The detector regression uses a synthetic loader diagnostic and signal alongside valid-looking version output. The real Wine probe did not produce that failure.

## Repeat the developer check

Start with the exact archive above in a private working directory. Preserve all security metadata. Stop if verification fails or macOS blocks execution. Use a fresh destination, never merge into an existing installation.

```sh
(
  set -eu
  umask 077
  archive=wine-stable-11.0_1-macos-x64.tar.xz
  echo "b50dc50ec7f41d58b115a6b685d4d1315ba3c797bd3aa0f49213f2703cb82388  $archive" | shasum -a 256 -c -
  tar xf "$archive"
  base="$HOME/Library/Application Support/io.github.louisboii747.Amphora/Runtimes"
  mkdir -p "$base"
  root="$base/wine-stable-11.0_1"
  mkdir "$root"
  ditto "Wine Stable.app/Contents/Resources/wine" "$root"
  cd "$root"
  file bin/wine
  codesign --verify --strict bin/wine
  codesign --verify --strict lib/wine/x86_64-unix/ntdll.so
  otool -L bin/wine lib/wine/x86_64-unix/ntdll.so
  DYLD_PRINT_LIBRARIES=1 bin/wine --version
)
```

From the repository root, build separately from the test host. Inspect the entitlements and select the printed path with Command-Shift-G in the Settings picker.

```sh
wine="$HOME/Library/Application Support/io.github.louisboii747.Amphora/Runtimes/wine-stable-11.0_1/bin/wine"
xcodebuild -project Amphora.xcodeproj -scheme Amphora -configuration Release \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath DerivedData build
app=DerivedData/Build/Products/Release/Amphora.app
codesign --verify --strict "$app"
codesign -dvv --entitlements - "$app"
printf '%s\n' "$wine"
open -n "$app"
```

For regression coverage, explicitly opt in only after checking the local file. The UI test executes the supplied path and expects Wine 11.0. XCTest grants extra sandbox access, so always repeat the ordinary build check independently.

```sh
TEST_RUNNER_AMPHORA_WINE_STABLE="$wine" ./script/test_runtime.sh \
  -only-testing:AmphoraUITests/ShellUITests/testWineStableVersion
```
