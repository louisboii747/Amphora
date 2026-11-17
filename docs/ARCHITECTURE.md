# Amphora architecture

## Current milestone

Amphora provides a native macOS application foundation and an experimental, user-selected Wine version check. It targets macOS 15 and later on Apple Silicon, uses Swift 6 language mode and strict concurrency checking, and has no external dependencies. The committed Xcode project and shared Amphora scheme are the build entry points. No project generator or package manager is required.

The application presents Library and Bottles as native empty destinations, plus Settings with appearance and Wine Runtime sections. It can inspect a chosen executable and attempt its version command. It does not automatically discover or download Wine, install games, create bottles, launch Windows processes, persist a library or claim game compatibility. Arbitrary external runtime execution is not established under the current sandbox.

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
| `Amphora/Resources/` | Asset catalogue and the application's sandbox entitlement. |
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

App Sandbox remains enabled. The only added permission is `com.apple.security.files.user-selected.read-only`, for files chosen through the native panel. There are no broad file exceptions, write permissions, network permissions, executable-writing entitlement, unsandboxed helper, quarantine changes or modifications to the selected executable.

Apple documents that [Process children inherit the parent sandbox](https://developer.apple.com/documentation/foundation/process), and that [user-selected read-only access](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.files.user-selected.read-only) grants file access. The [sandbox inheritance reference](https://developer.apple.com/library/archive/documentation/Miscellaneous/Reference/EntitlementKeyReference/Chapters/EnablingAppSandbox.html) distinguishes static rights from rights granted after launch. A file picker grant is not treated as a general execution permission or proof that a Wine child can access neighboring libraries and resources. The executable-writing entitlement described in that reference is not a fix for launching arbitrary existing runtimes.

The actual local experiment on macOS 27.2.1 used an arm64 C fixture at `/private/tmp/amphora-runtime-probe/wine fixture`. It accepted only `--version` and printed `wine-0.0.0 (Amphora test fixture, not Wine)`:

1. The fixture executed successfully from the terminal.
2. The same production detector and runner, compiled into a separate temporary command-line diagnostic, returned that version successfully. The Amphora app's entitlements were not changed for this comparison.
3. Selecting the fixture through Amphora's native panel allowed metadata checks but Process.run failed with NSCocoaErrorDomain code 4 and the system message that the file did not exist. The file still existed and ran through the command-line diagnostic. Amphora displayed "Runtime not verified".
4. Selecting `/usr/bin/printf` through the same panel successfully launched a real child, captured its `--version` rejection on stderr and reported exit status 1 as unverified.
5. Inspection of the signed app confirmed app-sandbox and user-selected.read-only, plus the existing Debug get-task-allow entitlement. A targeted unified-log search did not capture a matching sandbox violation, so an exact sandbox subrule is not asserted.

The difference is consistent with the documented sandbox restrictions. It is an integration blocker for promising arbitrary external Wine execution, not grounds to disable sandboxing or reinterpret an error as success. No actual Wine installation was found in PATH or the checked Homebrew, `/usr/local/bin` and common Applications locations, so no real Wine binary was tested. Future runtime distribution, dependent-file access, architecture, signing and process management need an explicit design and real Wine testing before a supported integration can be claimed.

Future bottle operations must define storage ownership and access rules before creating or removing user data. Persistence belongs behind application operations, separate from view state. No database format or package has been selected. Avoid passing untrusted game paths or arguments through a shell; a future process launcher should use explicit executable URLs and argument arrays.

## Planned graphics backends

WineD3D, DXVK and DXMT remain evaluation candidates from the product vision. D3DMetal is also a possible future integration subject to Apple's terms. No backend is bundled, selected, detected or promised by the current app. Merely offering a backend in a menu would not establish compatibility.

A future runtime implementation should report the graphics options that its exact build supports. Backend installation and per-bottle configuration belong at the runtime boundary; SwiftUI should display supported choices and validation results. Backend combinations, translated CPU execution, OS requirements and per-game behaviour will need explicit testing. Do not assume that DirectX-to-Vulkan or DirectX-to-Metal translation works across all games or runtime builds.

## Licensing and distribution

Amphora's code remains under the repository's MIT licence, with Louis Hinchliffe's copyright notice preserved. The unchanged LICENSE is also copied into the application bundle. The app is intended to remain free, including advanced features.

MIT licensing of Amphora does not grant rights to future Wine builds, graphics components, proprietary Apple software, launchers, artwork or games. Before adding any third-party component, review the exact upstream version, licence, source-availability obligations, attribution requirements, modification terms and redistribution conditions. In particular, availability as a download does not establish a right to bundle it. D3DMetal must not be treated as an MIT component or assumed redistributable. Record approved versions and notices alongside the implementation. These are engineering review requirements; no component-specific distribution clearance has been completed.

The current targets use local ad hoc signing without a team identifier. Xcode disables hardened runtime for this local signing identity, even though the application target requests it. Local builds do not establish Developer ID signing, release hardened-runtime behaviour, notarization, Gatekeeper acceptance or release distribution. Those are later milestones.

## Validation

Use the build and test commands in the [README](../README.md#development). The shared scheme includes unit and UI test targets. UI tests operate real macOS windows and require an available graphical login session and permission for developer UI automation. Destination and appearance screenshots are saved as result-bundle attachments for visual inspection; passing an assertion alone is not visual approval.

Unit tests exercise navigation and container ownership, plus invalid URLs, missing/non-executable files, directories, exact URL/argument forwarding, Wine-style output on both streams, unsupported output, failed exits, signals, launch errors, cancellation and timeouts. Selection tests cover replacement, stale results and shutdown cleanup. Real subprocess tests verify literal arguments, both output streams, output limits, termination-resistant children, cancellation with PID-exit checks and inherited pipe writers. Fixed shell scripts appear only as controlled lifecycle fixtures in tests; selected user paths are passed as separate arguments, never interpolated into script text.

UI tests exercise real sidebar clicks, shortcuts, Settings, window reopening and appearance persistence. The runtime UI test selects `/usr/bin/printf` through NSOpenPanel, verifies the real process's failed version result and checks that cancelling a later picker preserves that result. It does not substitute a fake successful Wine installation.

The native build and runtime experiments use an arm64 Mac with Xcode 27.2, Swift 6.4.2 and macOS 27.2.1. The pretty-ui checker does not support Swift files; native states are inspected through actual windows and test attachments. The existing native design, light/dark appearance, branding and MIT licence remain in place.

The final run passed 31 Swift Testing tests and five XCTest UI tests, with zero failures. Parameterized inputs expand these 36 reported tests into 50 runs in the result summary. The final build-and-run script also succeeded. Native inspection confirmed the current external-fixture failure diagnostic, and screenshots cover both appearances and the real system-tool failure.

The milestone's validation commands, run from the repository root, are:

```sh
./script/build_and_run.sh --verify
xcodebuild -project Amphora.xcodeproj -scheme Amphora \
  -configuration Debug -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath DerivedData \
  -resultBundlePath /private/tmp/amphora-runtime-final.xcresult test
```

The standalone diagnostic was compiled from the same `Amphora/Runtime` sources using `xcrun swiftc -swift-version 6 -parse-as-library`; its main function called WineRuntimeDetector.validate with the fixture URL. It was a temporary diagnostic, not an alternative shipped app or sandbox workaround.

Manually verify appearance, VoiceOver reading order, full keyboard access, increased contrast, reduced transparency, window resizing and system appearance changes on the minimum supported macOS version. Build success on a newer SDK does not prove those behaviours on macOS 15. No game, runtime or graphics behaviour can be validated by these foundation tests.
