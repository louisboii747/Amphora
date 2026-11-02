<p align="center">
  <img src="docs/assets/logo.svg" width="128" height="128" alt="Amphora app icon: an ivory ceramic amphora behind rose-coloured glass waves on burgundy, with transparent rounded corners">
</p>

<h1 align="center">Amphora</h1>

<p align="center"><strong>Windows games, on your Mac.</strong></p>

<p align="center">
  Amphora is a free macOS game compatibility app in the making. The plan is to bring Wine environments, Windows game installation, graphics translation and troubleshooting tools into one carefully designed native application.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/status-early%20development-9A5C64?style=flat-square" alt="Status: early development">
  <img src="https://img.shields.io/badge/platform-macOS-242424?style=flat-square&amp;logo=apple&amp;logoColor=white" alt="Platform: macOS">
  <img src="https://img.shields.io/badge/Apple%20Silicon-initial%20target-242424?style=flat-square" alt="Initial target: Apple Silicon">
  <img src="https://img.shields.io/badge/price-free-242424?style=flat-square" alt="Planned price: free">
  <a href="LICENSE"><img src="https://img.shields.io/badge/licence-MIT-242424?style=flat-square" alt="MIT Licence"></a>
</p>

<p align="center">
  <a href="#the-idea">The idea</a> ·
  <a href="#planned-features">Planned features</a> ·
  <a href="#compatibility">Compatibility</a> ·
  <a href="#roadmap">Roadmap</a> ·
  <a href="#development">Development</a> ·
  <a href="#licence">Licence</a>
</p>

> [!IMPORTANT]
> **Amphora is at the beginning of development.** This repository does not yet contain a runnable macOS app, a Wine integration, or a downloadable release. Everything described below is a design goal unless explicitly marked as implemented. No game compatibility claims have been tested or established.

## The idea

Running a Windows game on a Mac can involve several separate decisions: choosing a Wine build, setting up a prefix (often called a *bottle*), installing the game, selecting the right graphics translation method and figuring out what went wrong when it refuses to start. Those tools already exist in different forms, but managing them should not require remembering a collection of terminal commands.

Amphora aims to put that work behind a native macOS interface while keeping the useful controls available. Someone who wants to install and play a game should have a clear path from installer to launch. Someone who wants to change DLL overrides, inspect logs or maintain several Wine environments should be able to do that without fighting the app.

The long-term ambition is a free alternative with the depth of established commercial Windows compatibility tools such as CrossOver. Reaching that level of compatibility will take considerable development and testing. **Amphora does not currently match CrossOver's features or game support**, and it will not be marketed as though it does.

The name comes from the amphora, a vessel historically used to store and transport wine. It's a small nod to the Wine compatibility layer that this project intends to use.

## Planned features

The following areas describe the intended product, not a list of features available today. We will build and validate the foundation before adding larger integrations.

### Wine bottles that are easy to manage

Each Windows game or launcher should be able to run inside a separate, configurable Wine environment. Amphora should make it straightforward to create a bottle, choose an appropriate runtime, install required components and manage the files inside it. More advanced controls, such as Windows version settings, environment variables and DLL overrides, should remain accessible when a game needs them.

Bottle management is also about avoiding accidental damage. The longer-term plan includes clear storage locations, sensible defaults, and deliberate actions for duplication, backup, export and removal. Amphora should explain what will happen to a game's files and saves before deleting anything.

### A proper game library

We want Amphora to remember installed games, their executable paths, artwork where available, launch arguments and associated bottles. Installing a standalone Windows executable should eventually be possible through a guided flow, with the option to inspect or adjust the environment before launching.

Support for storefront launchers such as Steam, GOG and Epic Games is a goal, but those integrations have their own quirks. They will be assessed and added individually rather than advertised as working before they have been tested.

### Runtime and graphics translation choices

Wine is only one part of the picture. On Apple Silicon, running many Windows games can also involve x86 translation and translating graphics APIs into ones macOS can use. Amphora should eventually manage compatible Wine versions and expose appropriate graphics and synchronization options per bottle or game.

Potential backends include WineD3D and projects such as DXVK or DXMT, where technically suitable. Access to Apple's D3DMetal technology and other third-party components depends on their licences and distribution conditions. **No particular backend is bundled, supported or promised at this stage.** The implementation will need to respect the terms of each upstream project.

### Useful diagnostics when something fails

Game compatibility is rarely all-or-nothing. A title might launch but show a black screen, require an additional runtime, or break after an update. Amphora should collect relevant launch output, explain which Wine version and settings were used, and provide a manageable way to reproduce or share a problem report.

Longer-term ideas include compatibility presets, clear warnings for settings that conflict, and a record of changes made to each bottle. Any community-supplied fixes would need review, versioning and an understandable explanation of what they change.

### A Mac app that behaves like a Mac app

The interface is planned around SwiftUI, with AppKit where native macOS behaviour calls for it. Keyboard navigation, accessibility, predictable window management, and useful status messages should be considered throughout development. We want the basic install-and-play path to remain approachable even as the advanced settings grow.

The application should prefer local storage for game and bottle information. If online metadata, update checks or diagnostic sharing are introduced later, their data use will be documented before those features ship.

## How a game would launch

The proposed workflow has a few stages. Each needs to work reliably before we can treat it as part of the product.

1. **Choose a game or installer.** Amphora accepts a Windows executable, or eventually an installation flow from a supported storefront.
2. **Select or create a bottle.** The app prepares a Wine environment with a chosen runtime and any required configuration.
3. **Launch through the compatibility stack.** Amphora starts the process with the selected Wine runtime and applicable translation settings, while keeping track of its output and exit state.
4. **Keep the setup for next time.** Once a game is installed and verified, its executable, bottle and settings appear together in the library.

This is a proposed user experience. There is no working implementation of these steps in the repository yet.

## Compatibility

The initial development target is **Apple Silicon Macs**. Exact minimum macOS and Xcode versions will be selected when the first application target is created and tested. Until then, any hardware or game support claims would be premature.

| Area | Current position |
| :--- | :--- |
| Apple Silicon | Intended first development and testing platform; no release available. |
| Intel Macs | Not part of the initial target. Future support is undecided. |
| Windows games | No games have been verified through Amphora yet. |
| DirectX and Vulkan translation | Under evaluation; backend support and licensing have not been finalised. |
| Storefront launchers | Planned for later milestones, with testing required for each launcher. |
| Online games and anti-cheat | Compatibility cannot be guaranteed. Kernel-level anti-cheat and platform restrictions may prevent some games from working. |

Even a mature compatibility app cannot promise that every Windows game will run on macOS. Performance and reliability depend on the game, Mac hardware, Wine build, translation layers, drivers, and third-party services. We intend to publish tested results and limitations as real builds become available.

## Roadmap

Amphora will be developed in small, reviewable steps. A milestone is complete only when it works on real hardware and its behaviour is documented; adding a button to the interface is not enough.

| Milestone | Scope | Status |
| :--- | :--- | :--- |
| Project foundation | Establish the repository, document the direction, and agree on the first architecture decisions. | In progress |
| Native app shell | Create a minimal macOS application with a clear separation between interface and runtime management. | Planned |
| First Windows executable | Install or select a Wine runtime, launch a basic Windows executable and capture errors reliably. | Planned |
| Bottle lifecycle | Create, inspect, configure and remove isolated Wine environments safely. | Planned |
| Game installation and library | Persist installed games and provide a usable launch experience. | Planned |
| Compatibility controls | Introduce tested runtime, graphics and per-game settings one at a time. | Planned |
| Broader testing and distribution | Validate real game compatibility, document requirements, and prepare reproducible releases. | Planned |

These milestones are not release dates. More detailed priorities will come from testing, not a promise to ship every planned feature at once.

## Development

There is **no Xcode project, Swift package or buildable application yet**, so there are no valid build and test commands to run. The current repository is a starting point for design and implementation. Once the native shell lands, this section will include verified requirements, commands and setup instructions.

You can clone the repository to follow along:

~~~sh
git clone https://github.com/louisboii747/Amphora.git
cd Amphora
~~~

### Technical direction

The implementation is expected to use Swift for application logic, SwiftUI for most of the interface, and AppKit for system integration where necessary. Runtime handling should be kept separate from the UI so that launching a process, managing a bottle and reporting an error can be tested without clicking through the application.

Wine installations, graphics backends and external launchers will need explicit version management and safe subprocess handling. We will avoid assuming that a component can be redistributed simply because it can be downloaded. Exact dependencies, installation methods and permission requirements will be documented as those decisions are made.

### How we intend to work

Development will be incremental. Changes should have a focused purpose, clear failure behaviour and tests appropriate to the work. Features involving real games, graphics, signing or macOS system integration will also need manual testing, since a successful automated build cannot prove that a game runs correctly.

As the project grows, architecture notes, reproducible bug reports and compatibility findings should live alongside the code. We would rather document a known limitation than quietly imply it has been solved.

## Free to use

**Amphora is intended to be free to use, including its advanced features.** There is no subscription, paid compatibility tier or paid upgrade planned. The purpose of the project is to make Windows gaming on Mac more accessible without charging for the application itself.

Free of charge does not mean that every game, launcher or dependency is free. Users will still need legitimate copies of their games, and some compatibility components may have separate licensing or distribution restrictions.

## Licence

Amphora is released under the [MIT Licence](LICENSE), with copyright held by Louis Hinchliffe. The licence allows you to use, modify and redistribute the project, including in commercial software, as long as you preserve its copyright and licence notices. The full terms are in the `LICENSE` file.

Amphora itself is intended to remain free to use. Its MIT licence applies to the code in this repository, not automatically to the Wine builds, graphics translation layers, game launchers or other third-party components that may be used later. Their own notices, licence obligations and distribution restrictions will be documented as they are introduced.

## Following the project

This repository is the place to track Amphora's development. As implementation begins, changes, limitations and testing notes will be recorded here. The [issue tracker](https://github.com/louisboii747/Amphora/issues) can be used for discussion when it is available to contributors; there is no beta programme or download to sign up for yet.

If you are interested in contributing later, documentation improvements, reproducible compatibility reports and focused fixes will be especially useful. Contribution guidelines will be added when there is enough working code to establish a sensible review and testing process.

## Acknowledgements

Amphora is an independent project. It is not affiliated with or endorsed by Apple, Microsoft, CodeWeavers, WineHQ or any game publisher. Product names and trademarks belong to their respective owners. References to Wine, CrossOver and graphics translation projects describe the technologies and existing software relevant to the project, not partnerships or current Amphora integrations.
