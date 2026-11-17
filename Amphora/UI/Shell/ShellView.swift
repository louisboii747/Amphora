import SwiftUI

struct ShellView: View {
    @Bindable var navigation: AppNavigation
    let runtimeSelection: WineRuntimeSelection
    @Binding var appearance: AppAppearance

    var body: some View {
        NavigationSplitView {
            SidebarView(selection: $navigation.selection)
                .navigationSplitViewColumnWidth(min: 180, ideal: 210, max: 280)
        } detail: {
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .navigationTitle(navigation.destination.title)
        }
        .navigationSplitViewStyle(.balanced)
        .frame(minWidth: 720, minHeight: 480)
    }

    @ViewBuilder
    private var detail: some View {
        switch navigation.destination {
        case .library:
            LibraryView()
        case .bottles:
            BottlesView()
        case .settings:
            SettingsView(runtimeSelection: runtimeSelection, appearance: $appearance)
        }
    }
}
