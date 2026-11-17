import SwiftUI

struct SidebarView: View {
    @Binding var selection: AppDestination?

    var body: some View {
        List(AppDestination.allCases, selection: $selection) { destination in
            Label(destination.title, systemImage: destination.systemImage)
                .tag(destination)
                .accessibilityIdentifier("sidebar.\(destination.rawValue)")
        }
        .listStyle(.sidebar)
        .accessibilityLabel("Sidebar")
        .safeAreaInset(edge: .bottom, alignment: .leading) {
            HStack(spacing: 10) {
                Image("BrandMark")
                    .resizable()
                    .frame(width: 32, height: 32)
                    .accessibilityHidden(true)

                Text("Amphora")
                    .font(.headline)
            }
            .padding(16)
        }
    }
}
