import SwiftUI

struct LibraryView: View {
    var body: some View {
        ContentUnavailableView {
            Label("No games yet", systemImage: "gamecontroller")
        } description: {
            Text("Your Windows games will appear here. Game installation and launching are planned for a future milestone.")
                .frame(maxWidth: 400)
        }
        .accessibilityIdentifier("library.empty")
    }
}
