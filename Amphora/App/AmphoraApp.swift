import AppKit
import SwiftUI

@main
struct AmphoraApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var dependencies = AppDependencies()
    @AppStorage("appAppearance") private var appearance: AppAppearance = .system

    var body: some Scene {
        Window("Amphora", id: "main") {
            ShellView(
                navigation: dependencies.navigation, runtimeSelection: dependencies.runtimeSelection, appearance: $appearance
            )
                .preferredColorScheme(appearance.colorScheme)
                .onAppear { appDelegate.runtimeSelection = dependencies.runtimeSelection }
        }
        .defaultSize(width: 960, height: 640)
        .windowResizability(.contentMinSize)
        .commands {
            AppCommands(navigation: dependencies.navigation)
            SidebarCommands()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    weak var runtimeSelection: WineRuntimeSelection?

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let runtimeSelection, runtimeSelection.isChecking else { return .terminateNow }
        Task {
            await runtimeSelection.cancelAndWait()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}
