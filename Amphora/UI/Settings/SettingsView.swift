import SwiftUI

struct SettingsView: View {
    @Binding var appearance: AppAppearance

    var body: some View {
        Form {
            Section {
                Picker("Appearance", selection: $appearance) {
                    ForEach(AppAppearance.allCases) { appearance in
                        Text(appearance.title).tag(appearance)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .accessibilityIdentifier("settings.appearance")
            } header: {
                Text("Appearance")
            } footer: {
                Text("Choose Light or Dark, or follow your Mac’s appearance with System.")
            }
        }
        .formStyle(.grouped)
    }
}
