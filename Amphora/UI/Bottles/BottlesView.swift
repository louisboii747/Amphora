import SwiftUI

struct BottlesView: View {
    var body: some View {
        ContentUnavailableView {
            Label("No bottles yet", systemImage: "shippingbox")
        } description: {
            Text("A bottle will keep a game’s Windows environment and settings together. Bottle creation and runtime management are not available yet.")
                .frame(maxWidth: 400)
        }
        .accessibilityIdentifier("bottles.empty")
    }
}
