import SwiftUI

struct AppCommands: Commands {
    let navigation: AppNavigation
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Show Amphora") {
                openWindow(id: "main")
            }
            .keyboardShortcut("0", modifiers: .command)
        }

        CommandGroup(replacing: .appSettings) {
            Button("Settings…") {
                show(.settings)
            }
            .keyboardShortcut(",", modifiers: .command)
        }

        CommandGroup(before: .sidebar) {
            ForEach(AppDestination.allCases) { destination in
                Button(destination.title) {
                    show(destination)
                }
                .keyboardShortcut(destination.keyboardShortcut, modifiers: .command)
            }

            Divider()
        }
    }

    private func show(_ destination: AppDestination) {
        navigation.select(destination)
        openWindow(id: "main")
    }
}
