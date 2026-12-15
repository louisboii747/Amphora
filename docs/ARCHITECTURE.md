# Amphora architecture

## Current milestone

Amphora provides a native macOS application foundation and an experimental, user-selected Wine version check. It targets macOS 15 and later on Apple Silicon, uses Swift 6 language mode and strict concurrency checking, and has no external dependencies. The committed Xcode project and shared Amphora scheme are the build entry points. No project generator or package manager is required.

The application presents Library and Bottles as native empty destinations, plus Settings with appearance and Wine Runtime sections. It can inspect a chosen executable and attempt its version command. It does not automatically discover or download Wine, install games, create bottles, launch Windows processes, persist a library or claim game compatibility. The ordinary sandboxed app ran an ARM64 fixture and reported `wine-11.0` from a scoped Intel Wine installation under Rosetta. The Wine executable failed a separate Gatekeeper assessment. See [Wine validation](WINE_VALIDATION.md) for provenance, dependencies, signing, reproduction and limits.

## Structure and ownership

| Location | Responsibility |
| :--- | :--- |
| `Amphora/App/AmphoraApp.swift` | Application entry point, main window lifetime, small AppKit lifecycle delegate and dependency ownership. |
| `Amphora/Application/AppDependencies.swift` | Concrete composition container owning navigation and runtime selection, with an injected runtime detector. |
| `Amphora/Application/AppNavigation.swift` | Main-actor observable navigation state shared by the sidebar and menu commands. |
| `Amphora/Application/AppDestination.swift` | Stable destination identities, without SwiftUI or AppKit dependencies. |
| `Amphora/Application/WineRuntimeSelection.swift` | Main-actor selection and validation state, task replacement, cancellation and shutdown coordination. |
| `Amphora/Runtime/` | File validation, Wine version parsing, process execution and the injected ProcessRunning test boundary. |
| `Amphora/UI/Shell/` | Split view, sidebar, presentation labels and native menu commands. |
| `Amphora/UI/Library/`, `Bottles/`, `Settings/` | Empty states and the native appearance/runtime settings form and file picker. |
| `Amphora/Resources/` | Asset catalogue and the application's sandbox entitlements. |
| `AmphoraTests/` | Swift Testing coverage for navigation, runtime validation, process lifecycle and selection ownership. |
| `AmphoraUITests/` | XCTest coverage for navigation, appearance, window reopening and real picker/process error handling. |
| `script/` | Local build/run entry point and reproducible brand asset generation. |

The app owns one dependency container using SwiftUI State. Its navigation and runtime selection objects use Observation and are isolated to the main actor. Views receive those objects explicitly; the container is not a global service locator. The container connects runtime selection to a WineRuntimeDetector actor through an asynchronous closure. Only the process-running boundary has a protocol, because validator tests need a real replacement there.

The navigation model always has a destination, starting at Library. SwiftUI's optional List selection is adapted at the model boundary: clearing selection preserves the current destination instead of leaving an unexplained blank detail pane. Both sidebar bindings and menu commands update the same object. Selection is session state and is not written to disk.

The app owns the System, Light or Dark appearance preference with AppStorage under the `appAppearance` key. System is the default, including when a stored raw value is unrecognized. A binding passes through the shell to Settings, while preferredColorScheme at the window root applies the choice to every destination. This preference uses native user defaults and does not require another state store, service or dependency.

## Native window and interaction model

There is one main Window scene. Its default content size is 960 by 640 points, with a 720 by 480 minimum. Native window restoration can restore size and placement according to macOS settings. The sidebar has a native adjustable width and the system's show/hide sidebar command. A small AppKit delegate returns false from [applicationShouldTerminateAfterLastWindowClosed](https://developer.apple.com/documentation/appkit/nsapplicationdelegate/applicationshouldterminateafterlastwindowclosed(_:)) so closing the main window leaves its reopen command available. No custom title bar or AppKit window controller is needed for this milestone.

Command-1, Command-2 and Command-3 select Library, Bottles and Settings. Command-comma and Amphora > Settings route to the same Settings destination. This sidebar destination is an explicit product requirement; there is no second Settings window or separate settings state. File > Show Amphora (Command-0) brings back the existing main window or reopens it after closing.

Native List selection provides arrow-key navigation, focus treatment and accessibility semantics. Labels use text alongside SF Symbols. The small sidebar logo is decorative and hidden from accessibility. Semantic text styles, system surfaces and an adaptive brand accent follow the selected appearance. The native segmented appearance control supports System, Light and Dark without changing the Mac's system settings. There are no custom animations.

The UI design contract is in [DESIGN.md](../DESIGN.md). The original [logo](assets/logo.svg) remains unchanged. App assets are rasterized from its embedded image and polygon clip path by `script/generate_brand_assets.swift`. The source raster is 256 by 256 pixels; larger app-icon variants are interpolated, not newly authored artwork. Higher-resolution source artwork would improve large Dock and Finder previews.

## Runtime selection and validation

WineRuntimeSection uses NSOpenPanel to choose one file. Accepting the panel starts validation; cancelling it preserves the previous selection and result. The chooser accepts files without guessing a Wine installation location. Selecting a file executes code, so the UI explains that only trusted Wine executables should be selected.

The implemented call direction is:

```text
WineRuntimeSection and NSOpenPanel
        |
WineRuntimeSelection on the main actor
        |
WineRuntimeDetector actor
        |
ProcessRunning / FoundationProcessRunner
        |
Foundation.Process: selected executable URL + ["--version"]
```

The detector checks that the URL is local, the target exists and is a regular file, and at least one Unix execute-permission bit is set. It follows symbolic links for metadata checks while retaining the selected executable URL. Permission bits are a preliminary check, not proof that macOS will permit execution. Actual launch failures remain structured errors.

The only probe is `--version`. A successful result requires normal termination with exit status zero and a trimmed output line beginning with `wine-` followed by a numeric version, on stdout or stderr. A version line is limited to 256 UTF-8 bytes. Wine-style suffixes such as Staging or build identifiers are accepted. Nonzero exits, signals and unrecognized output are not reported as verified. Error diagnostics are limited to 2,048 characters.

WineRuntimeValidation contains the selected URL and reported version. This establishes only that this command returned a recognizable string. It does not authenticate the executable, inspect a complete Wine installation, test Rosetta, verify dependencies, create a prefix or establish Windows game compatibility. The UI says "Version command completed", rather than claiming a supported or compatible runtime.

Selection and results last for the app session. There is no stored path, security-scoped bookmark or automatic probe at launch. Reopening the main window retains the current session state; restarting the app requires selection again. Security-scoped access is started for validation and balanced with stopAccessingSecurityScopedResource when validation finishes, fails or is cancelled.

### Process lifetime and concurrency

File checks run on the detector actor. Foundation.Process, pipe reads and stopping run in a utility-priority detached task, off the main actor. The executable URL and argument array are assigned directly; no command text is constructed from the selected path, and no shell is introduced by the app. A user-selected script can still invoke its own interpreter. Standard input is the null device, the working directory is the app's temporary directory, and the process inherits the app's environment.

The runner polls two nonblocking pipes and limits each stream to 64 KiB. It does not wait for EOF or use waitUntilExit, so a descendant holding a pipe open cannot stall result collection. UTF-8 decoding replaces malformed bytes rather than trapping.

There is a five-second monitored execution deadline. Cancellation, timeout, output overflow and read failure trigger Process.terminate, allow 250 milliseconds for termination, then send SIGKILL to the direct child if needed. The runner allows up to one further second to confirm termination. Failure to confirm stopping is a separate error. The only unchecked Sendable type is a private cancellation flag protected by NSLock; Process and pipe handling remain on their worker task.

Selecting another file first cancels and awaits the previous request before starting a new probe. Request identities prevent stale results from replacing a newer selection. Cancel displays a stopping state until cleanup finishes. Normal Quit returns terminateLater while the active selection task is cancelled and awaited. Closing the main window retains the app and session as before.

This is a bounded version probe, not a Wine process manager. Detached descendants, a Wine server, force-quitting the app and descendants that ignore termination are not covered by the direct-child SIGKILL fallback. Blocking filesystem or OS spawn calls are not interruptible through Foundation.Process and can delay cancellation or deadline handling on an unresponsive volume. Those limits must be addressed before adding long-lived Wine or game processes.

### Sandbox and security

For [issue #1](https://github.com/louisboii747/Amphora/issues/1), the direct-distribution prototype keeps App Sandbox and the existing user-selected read-only grant. It adds one [temporary file exception](https://developer.apple.com/library/archive/documentation/Miscellaneous/Reference/EntitlementKeyReference/Chapters/AppSandboxTemporaryExceptionEntitlements.html) to the app target in Debug and Release.

| Entitlement | Sole home-relative entry |
| :--- | :--- |
| `com.apple.security.temporary-exception.files.home-relative-path.read-only` | `/Library/Application Support/io.github.louisboii747.Amphora/Runtimes/` |

This is the user's real home directory outside the sandbox container. The trailing slash scopes static read access to the whole subtree, including files the user never selects. Keep unrelated data out of it. The app gains no new write grant. It never stages or discovers binaries. The user still selects a trusted executable and the existing ProcessRunning implementation launches it in place. No helper, network grant, executable-writing permission, quarantine change, signing override or runtime exception for JIT or library validation is required.

Apple documents [sandbox inheritance for Process children](https://developer.apple.com/documentation/foundation/process) and distinguishes [static rights from dynamic grants](https://developer.apple.com/library/archive/documentation/Miscellaneous/Reference/EntitlementKeyReference/Chapters/EnablingAppSandbox.html). The panel let Amphora read metadata. In this experiment only the static directory exception enabled the external fixture to start. This is an observed effect of a temporary read entitlement on one OS version. Apple does not promise general execution rights through this key. A child still inherits sandbox restrictions and could access sensitive app-container data. The directory is neither an executable allowlist nor a trust boundary. Other processes running as the user could replace a file between checks or before Check Again.

#### Ordinary build verification

The comparison used macOS 27.2.1 (26B131), arm64, Xcode 27.3 (27C47) and Swift 6.4.4. The thin arm64 C executable had a linker-generated ad hoc signature. Both ordinary Debug apps were signed ad hoc without a team, with App Sandbox, user-selected read-only and Debug get-task-allow. The only policy difference was the entry above. Settings ran the same fixture through NSOpenPanel, WineRuntimeDetector and FoundationProcessRunner.

| Build and location | Result |
| :--- | :--- |
| Terminal, `/private/tmp` | Printed the fixture version, exit 0 |
| Original app, `/private/tmp` or container Application Support | Metadata readable, launch failed |
| Original entitlements, external Runtimes subdirectory | Same launch failure |
| Scoped exception, same external path and binary | Version command completed with `wine-0.0.0 (Amphora ARM64 fixture)` |
| Scoped exception, original `/private/tmp` path | Same launch failure |

The failure was `NSCocoaErrorDomain 4: The file “wine fixture” doesn’t exist.` The file remained present. The comparison isolates the entitlement's effect without identifying a specific sandbox denial rule.

To repeat with the normal build, run these commands from the repository root and select each printed path via Settings > Wine Runtime > Choose Wine Executable (Command-Shift-G).

```sh
root="$HOME/Library/Application Support/io.github.louisboii747.Amphora/Runtimes"
mkdir -p "$root"
inside="$(mktemp -d "$root/probe.XXXXXX")"
outside="$(mktemp -d /private/tmp/amphora.XXXXXX)"
xcrun --sdk macosx clang -arch arm64 AmphoraUITests/RuntimeFixture.c -o "$outside/wine fixture"
cp "$outside/wine fixture" "$inside/wine fixture"
codesign -dv "$inside/wine fixture"
"$outside/wine fixture" --version
./script/build_and_run.sh --verify
codesign -d --entitlements - DerivedData/Build/Products/Debug/Amphora.app
printf '%s\n' "$inside/wine fixture" "$outside/wine fixture"
```

For the original policy, use `git show cee8c9b:Amphora/Resources/Amphora.entitlements > "$outside/original.entitlements"` and build with the following override. Quit the previous instance, open this app and select the same inside path. Remove the two temporary probe directories after comparing.

```sh
xcodebuild -project Amphora.xcodeproj -scheme Amphora -configuration Debug \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath DerivedData/control \
  CODE_SIGN_ENTITLEMENTS="$outside/original.entitlements" build
open DerivedData/control/Build/Products/Debug/Amphora.app
```

**XCTest can mask the blocker.** Xcode added a temporary absolute-path read-only exception for `/` and test-related Mach lookups to the test host. Even the original sandboxed UI test launched the fixture from `/private/tmp`. The signed-host unit test checks the scoped key separately. Repeat the ordinary build comparison whenever the policy, signing or OS changes.

#### Distribution decision and limits

Direct distribution lets us test this narrow grant without committing to Mac App Store approval. Removing App Sandbox would expand access for the entire app and its children. A separately signed XPC service could isolate a different policy but would need authenticated requests, strict executable selection and lifecycle handling. Neither is justified for this bounded check. Revisit isolation before running untrusted Windows code. If the temporary exception stops working, report the launch error and reassess the design. There is no automatic fallback.

For a future managed runtime, evaluate a versioned directory under this root with an independently trusted installer, or a sealed runtime bundled with the signed app. The former permits independent updates but requires provenance checks, protection against path substitution and verification of the entire dependency tree. Bundling couples updates to the app and requires redistribution clearance. A future installer must verify expected publisher and integrity before use. Local ad hoc signatures authenticate no publisher. Preserve quarantine and test Gatekeeper on clean machines. No installer or signature trust policy is implemented.

Future bottle operations must define storage ownership and access rules before creating or removing user data. Persistence belongs behind application operations, separate from view state. No database format or package has been selected. Avoid passing untrusted game paths or arguments through a shell; a future process launcher should use explicit executable URLs and argument arrays.

## Planned Runtime Manager and Setup Assistant

This is a design proposal. Today the user chooses a file in Settings and the detector checks its version. No managed installation or onboarding runs.

### First launch

A native Setup Assistant in the main window should quietly check the Mac first. If a verified compatible installation is ready, go straight to Library. Otherwise show one recommended setup with download size, required space, publisher and any required licence or system approval. Use one primary Continue action, an option to defer and an expandable details view. Keep ordinary setup independent of Homebrew, Terminal and finding a Wine binary. Use the system type, materials, spacing and controls in [DESIGN.md](../DESIGN.md), keyboard navigation and VoiceOver announcements for phase changes.

During setup, show the current component, bytes transferred and determinate progress when totals are known. Use a system activity indicator for checks without a measurable total. Let the user cancel, retry a failed step or return later. Explain failures in plain language with a specific next action. Offer diagnostic details separately. Only report readiness after verification.

### Ownership and resolution

AppDependencies should inject a Runtime Manager actor into a main-actor setup model. The actor owns the installation transaction and exposes progress and outcomes. SwiftUI renders that state and sends actions. Keep WineRuntimeDetector and ProcessRunning responsible for the bounded version check.

1. Detect the hardware architecture independently of the current process, macOS version and build, GPU and Metal capabilities, available storage and whether required translated execution works. Recheck after OS changes. If translation is required and supported, use Apple's system approval flow. If unavailable, choose a verified native alternative or explain the incompatibility.
2. Resolve a signed catalogue against those capabilities. Pin exact Wine, library and graphics versions with compatible architectures, OS ranges, dependency edges, byte sizes, hashes, expected signers and licence metadata. Reject conflicts, missing dependencies and cycles before downloading. Reuse verified components.
3. Automatically select the highest-priority tested backend matching the GPU, OS, Wine build and required graphics APIs. Include any translation dependencies in the resolved plan. Only fall back to an eligible tested combination. Report unsupported configurations explicitly and allow future per-game overrides.

### Installation and recovery

The current read-only runtime grant cannot install updates. A future installer needs a separate, narrowly authorised write path and authenticated requests restricted to approved catalogue entries. Keep the ordinary app read-only. Isolate staging from active versions, reject archive traversal and escaping links, preserve quarantine and verify catalogue freshness, archive integrity, nested code identities and system policy before execution. Retain a receipt with versions, hashes and notices.

Persist each transaction phase. Cancel transfers cooperatively and discard incomplete extraction. Retry transient failures with bounded backoff and revalidate any resumed bytes. Stop on trust failures. On restart reconcile the journal with disk, discard invalid staging and offer to resume the last safe step. Never remove a working version to make room automatically.

Publish complete immutable version directories and probe the final path from the ordinary app before atomically switching the active receipt. Require the expected version and separate dependency and backend checks. Keep the previous verified compatible version for rollback if activation or later health checks fail. Apply the same checks to updates and rollback, honour revocations and retain versions pinned by running processes or future bottles. Keep user data separate from replaceable runtime files.

## Planned graphics backends

WineD3D, DXVK and DXMT remain evaluation candidates from the product vision. D3DMetal is also a possible future integration subject to Apple's terms. No backend is bundled, selected, detected or promised by the current app. Merely offering a backend in a menu would not establish compatibility.

A future runtime implementation should report the graphics options that its exact build supports. Backend installation and per-bottle configuration belong at the runtime boundary; SwiftUI should display supported choices and validation results. Backend combinations, translated CPU execution, OS requirements and per-game behaviour will need explicit testing. Do not assume that DirectX-to-Vulkan or DirectX-to-Metal translation works across all games or runtime builds.

## Licensing and distribution

Amphora's code remains under the repository's MIT licence, with Louis Hinchliffe's copyright notice preserved. The unchanged LICENSE is also copied into the application bundle. The app is intended to remain free, including advanced features.

MIT licensing of Amphora does not grant rights to future Wine builds, graphics components, proprietary Apple software, launchers, artwork or games. Before adding any third-party component, review the exact upstream version, licence, source-availability obligations, attribution requirements, modification terms and redistribution conditions. In particular, availability as a download does not establish a right to bundle it. D3DMetal must not be treated as an MIT component or assumed redistributable. Record approved versions and notices alongside the implementation. These are engineering review requirements; no component-specific distribution clearance has been completed.

The current targets use local ad hoc signing without a team identifier. Both configurations request Hardened Runtime. Xcode 27.3 disabled it for ad hoc Debug. The local Release signature showed `adhoc,runtime` and passed strict signature verification, but still included `get-task-allow`. The ordinary Release app also returned the fixture version from the scoped path. Neither build establishes Developer ID signing, notarization, Gatekeeper acceptance or readiness for distribution. [Hardened Runtime](https://developer.apple.com/documentation/security/hardened-runtime) protects process integrity separately from sandbox access. For direct release, sign nested code and the app with appropriate Developer ID identities and secure timestamps, verify runtime flags on each executable, omit get-task-allow, and [notarize](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) and staple the distribution. Verify the runtime’s own library loading and signing requirements independently. The fixture exercises no third-party libraries, Rosetta, Wine server, bottle filesystem access or Windows software.

## Validation

Use the build and test commands in the [README](../README.md#development). The shared scheme includes unit and UI test targets. UI tests operate real macOS windows and require an available graphical login session and permission for developer UI automation. Destination and appearance screenshots are saved as result-bundle attachments for visual inspection; passing an assertion alone is not visual approval.

Unit tests exercise navigation and container ownership, plus invalid URLs, missing/non-executable files, directories, exact URL/argument forwarding, Wine-style output on both streams, unsupported output, failed exits, signals, launch errors, cancellation and timeouts. Selection tests cover replacement, stale results and shutdown cleanup. Real subprocess tests verify literal arguments, both output streams, output limits, termination-resistant children, cancellation with PID-exit checks and inherited pipe writers. Fixed shell scripts appear only as controlled lifecycle fixtures in tests; selected user paths are passed as separate arguments, never interpolated into script text.

UI tests exercise real sidebar clicks, shortcuts, Settings, window reopening and appearance persistence. The system-tool UI test selects `/usr/bin/printf` through NSOpenPanel, verifies the real process's failed version result and checks that cancelling a later picker preserves that result.

Run `./script/test_runtime.sh` for both suites including the ARM64 integration test. The separate [Wine Stable picker test](WINE_VALIDATION.md#repeat-the-developer-check) skips unless explicitly given a trusted local executable via TEST_RUNNER_AMPHORA_WINE_STABLE. The script compiles the local fixture in a unique private directory, verifies its signature, creates two alternate names for failure and cancellation, and removes the files on exit. Only the UI test reads the fixture directory from the test runner environment. Without staging, that case skips. To focus on it, pass `-only-testing:AmphoraUITests/ShellUITests/testExternalARM64Probe`.

The picker test checks the exact stdout version on success, both streams on exit 23 and cancellation of a slow invocation. The runner tests independently check launch failure and child termination by PID. The fixture only accepts `--version`. Its output deliberately resembles Wine to exercise the parser.

Manually verify appearance, VoiceOver reading order, full keyboard access, increased contrast, reduced transparency, window resizing and system appearance changes on the minimum supported macOS version. Build success on a newer SDK does not prove those behaviours on macOS 15. The runtime tests cover version probing only. They provide no evidence of game or graphics compatibility.
