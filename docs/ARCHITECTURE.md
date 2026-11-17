# Amphora architecture

## Current milestone

Amphora currently provides a native macOS application foundation. It targets macOS 15 and later on Apple Silicon, uses Swift 6 language mode and strict concurrency checking, and has no external dependencies. The committed Xcode project and shared Amphora scheme are the build entry points. No project generator or package manager is required.

The application presents Library and Bottles as native empty destinations, plus Settings with an appearance control. It does not install games, create bottles, discover runtimes, launch Windows processes, persist a library or claim game compatibility.

## Structure and ownership

| Location | Responsibility |
| :--- | :--- |
| `Amphora/App/AmphoraApp.swift` | Application entry point, main window lifetime, small AppKit lifecycle delegate and dependency ownership. |
| `Amphora/Application/AppDependencies.swift` | Small concrete composition container, currently owning navigation only. |
| `Amphora/Application/AppNavigation.swift` | Main-actor observable navigation state shared by the sidebar and menu commands. |
| `Amphora/Application/AppDestination.swift` | Stable destination identities, without SwiftUI or AppKit dependencies. |
| `Amphora/UI/Shell/` | Split view, sidebar, presentation labels and native menu commands. |
| `Amphora/UI/Library/`, `Bottles/`, `Settings/` | Empty states and the native appearance settings form. |
| `Amphora/Resources/` | Asset catalogue and the application's sandbox entitlement. |
| `AmphoraTests/` | Swift Testing coverage for navigation transitions and container ownership. |
| `AmphoraUITests/` | XCTest coverage for sidebar and keyboard routing, window reopening, appearance persistence and destination snapshots. |
| `script/` | Local build/run entry point and reproducible brand asset generation. |

The app owns one dependency container using SwiftUI State. Its navigation object uses Observation and is isolated to the main actor. Views receive that object explicitly; the container is not a global service locator. The container is concrete because there are no interchangeable service implementations yet.

The navigation model always has a destination, starting at Library. SwiftUI's optional List selection is adapted at the model boundary: clearing selection preserves the current destination instead of leaving an unexplained blank detail pane. Both sidebar bindings and menu commands update the same object. Selection is session state and is not written to disk.

The app owns the System, Light or Dark appearance preference with AppStorage under the `appAppearance` key. System is the default, including when a stored raw value is unrecognized. A binding passes through the shell to Settings, while preferredColorScheme at the window root applies the choice to every destination. This preference uses native user defaults and does not require another state store, service or dependency.

## Native window and interaction model

There is one main Window scene. Its default content size is 960 by 640 points, with a 720 by 480 minimum. Native window restoration can restore size and placement according to macOS settings. The sidebar has a native adjustable width and the system's show/hide sidebar command. A small AppKit delegate returns false from [applicationShouldTerminateAfterLastWindowClosed](https://developer.apple.com/documentation/appkit/nsapplicationdelegate/applicationshouldterminateafterlastwindowclosed(_:)) so closing the main window leaves its reopen command available. No custom title bar or AppKit window controller is needed for this milestone.

Command-1, Command-2 and Command-3 select Library, Bottles and Settings. Command-comma and Amphora > Settings route to the same Settings destination. This sidebar destination is an explicit product requirement; there is no second Settings window or separate settings state. File > Show Amphora (Command-0) brings back the existing main window or reopens it after closing.

Native List selection provides arrow-key navigation, focus treatment and accessibility semantics. Labels use text alongside SF Symbols. The small sidebar logo is decorative and hidden from accessibility. Semantic text styles, system surfaces and an adaptive brand accent follow the selected appearance. The native segmented appearance control supports System, Light and Dark without changing the Mac's system settings. There are no custom animations.

The UI design contract is in [DESIGN.md](../DESIGN.md). The original [logo](assets/logo.svg) remains unchanged. App assets are rasterized from its embedded image and polygon clip path by `script/generate_brand_assets.swift`. The source raster is 256 by 256 pixels; larger app-icon variants are interpolated, not newly authored artwork. Higher-resolution source artwork would improve large Dock and Finder previews.

## Planned runtime boundary

Runtime integration will be added when the first executable milestone begins. There is deliberately no empty Runtime directory, runtime protocol, fake bottle model or unused process service in this milestone.

The intended call direction is:

```text
SwiftUI presentation
        |
Application operations and observable results
        |
Runtime integration and local storage implementations
        |
External executables, bottle files and graphics components
```

Views should request application operations rather than construct command lines or manipulate Wine prefixes. Application operations should own validation, cancellation, progress and user-facing errors. Runtime integration should own executable discovery, version identity, subprocess arguments and environment, output capture, exit status and process lifetime. Long-running work must not block the main actor. Introduce protocols only where a real integration needs replacement in focused tests.

Future bottle operations must define storage ownership and access rules before creating or removing user data. Persistence belongs behind application operations, separate from view state. No database format or package has been selected. Avoid passing untrusted game paths or arguments through a shell; a future process launcher should use explicit executable URLs and argument arrays.

The current app uses App Sandbox with no network, user-file or automation entitlements. This is sufficient for navigation and empty states. It is not a proven permission model for Wine or Windows processes. Subprocess execution, inherited sandbox restrictions, Rosetta requirements, file access, hardened runtime and signing must be evaluated on real hardware before choosing a runtime distribution and entitlement strategy. No permissions or runtime exceptions have been preemptively granted.

## Planned graphics backends

WineD3D, DXVK and DXMT remain evaluation candidates from the product vision. D3DMetal is also a possible future integration subject to Apple's terms. No backend is bundled, selected, detected or promised by the current app. Merely offering a backend in a menu would not establish compatibility.

A future runtime implementation should report the graphics options that its exact build supports. Backend installation and per-bottle configuration belong at the runtime boundary; SwiftUI should display supported choices and validation results. Backend combinations, translated CPU execution, OS requirements and per-game behaviour will need explicit testing. Do not assume that DirectX-to-Vulkan or DirectX-to-Metal translation works across all games or runtime builds.

## Licensing and distribution

Amphora's code remains under the repository's MIT licence, with Louis Hinchliffe's copyright notice preserved. The unchanged LICENSE is also copied into the application bundle. The app is intended to remain free, including advanced features.

MIT licensing of Amphora does not grant rights to future Wine builds, graphics components, proprietary Apple software, launchers, artwork or games. Before adding any third-party component, review the exact upstream version, licence, source-availability obligations, attribution requirements, modification terms and redistribution conditions. In particular, availability as a download does not establish a right to bundle it. D3DMetal must not be treated as an MIT component or assumed redistributable. Record approved versions and notices alongside the implementation. These are engineering review requirements; no component-specific distribution clearance has been completed.

The current targets use local ad hoc signing without a team identifier. Xcode disables hardened runtime for this local signing identity, even though the application target requests it. Local builds do not establish Developer ID signing, release hardened-runtime behaviour, notarization, Gatekeeper acceptance or release distribution. Those are later milestones.

## Validation

Use the build and test commands in the [README](../README.md#development). The shared scheme includes unit and UI test targets. UI tests operate real macOS windows and require an available graphical login session and permission for developer UI automation. Destination and appearance screenshots are saved as result-bundle attachments for visual inspection; passing an assertion alone is not visual approval.

Unit tests exercise initial navigation, command and sidebar selection in both directions, deselection recovery, transitions through Settings, injected-state identity and isolation between containers. UI tests exercise real sidebar clicks, shortcuts, the single-window Settings route and reopening a closed window. The appearance test selects System, Light and Dark, verifies each selection after relaunch, captures Settings and Library, and restores the original preference.

The application build, seven unit tests (including two parameterized tests) and four UI tests passed on an arm64 Mac with Xcode 27.2, Swift 6.4.2 and macOS 27.2.1. The build-and-run script also passed its process verification. Live inspection covered light and dark switching across Settings and Library, arrow-key selection and Command-comma. Captured screenshots confirmed System returned to the current Mac's light appearance. The dark accent was adjusted to retain readable white selected-control text. The pretty-ui HTML checker validated the temporary design comparisons after icon corrections; it does not support Swift files, so native changes were inspected directly.

Manually verify appearance, VoiceOver reading order, full keyboard access, increased contrast, reduced transparency, window resizing and system appearance changes on the minimum supported macOS version. Build success on a newer SDK does not prove those behaviours on macOS 15. No game, runtime or graphics behaviour can be validated by these foundation tests.
