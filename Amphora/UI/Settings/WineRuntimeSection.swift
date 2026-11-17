import AppKit
import SwiftUI

struct WineRuntimeSection: View {
    let selection: WineRuntimeSelection
    @State private var isChoosing = false

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                if let url = selection.executableURL {
                    Text(url.path)
                        .font(.callout)
                        .textSelection(.enabled)
                        .accessibilityLabel("Selected executable: \(url.path)")
                }

                status

                HStack {
                    Button("Choose Wine Executable…", action: chooseExecutable)
                        .disabled(isChoosing)
                        .accessibilityIdentifier("runtime.choose")

                    if selection.isChecking {
                        Button("Cancel", action: selection.cancel)
                            .disabled(selection.status == .cancelling)
                            .accessibilityIdentifier("runtime.cancel")
                    } else if let url = selection.executableURL {
                        Button("Check Again") { selection.select(url) }
                            .accessibilityIdentifier("runtime.checkAgain")
                    }
                }
            }
            .accessibilityElement(children: .contain)
        } header: {
            Text("Wine Runtime")
        } footer: {
            Text("Only choose a Wine executable you trust; Amphora runs --version. macOS may block external runtimes. No game compatibility is tested. Selection is not saved.")
        }
    }

    @ViewBuilder
    private var status: some View {
        switch selection.status {
        case .notSelected:
            Text("No runtime selected")
                .foregroundStyle(.secondary)
        case .checking, .cancelling:
            HStack {
                ProgressView().controlSize(.small)
                Text(selection.status == .cancelling ? "Stopping version check…" : "Checking runtime…")
            }
            .accessibilityElement(children: .combine)
        case let .checked(result):
            Label("Version command completed", systemImage: "checkmark.circle")
                .accessibilityIdentifier("runtime.checked")
            LabeledContent("Reported version", value: result.reportedVersion)
                .textSelection(.enabled)
        case let .failed(error):
            Label("Runtime not verified", systemImage: "exclamationmark.triangle")
                .accessibilityIdentifier("runtime.failed")
            Text(error.message)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
                .accessibilityIdentifier("runtime.error")
        case .cancelled:
            Text("Version check cancelled")
                .foregroundStyle(.secondary)
        }
    }

    private func chooseExecutable() {
        let panel = NSOpenPanel()
        panel.title = "Choose Wine Executable"
        panel.message = "Choose a trusted Wine executable to run with --version."
        panel.prompt = "Check Version"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.resolvesAliases = true
        isChoosing = true
        panel.begin { response in
            isChoosing = false
            if response == .OK, let url = panel.url {
                selection.select(url)
            }
        }
    }
}

private extension WineRuntimeError {
    var message: String {
        switch self {
        case .notFileURL:
            "Choose an executable file on this Mac."
        case .fileUnavailable:
            "The selected file is missing or cannot be read. Choose it again to grant access."
        case .notRegularFile:
            "Choose the Wine executable itself, rather than a folder or application bundle."
        case .notExecutable:
            "The selected file is not executable under Amphora’s current permissions. Check the file and its permissions, then select it again."
        case let .process(error):
            switch error {
            case let .launchDenied(details):
                "macOS denied execution. Sandbox restrictions or file permissions may prevent this runtime from running. \(details)"
            case let .launchFailed(details):
                "macOS could not launch the executable. Sandbox restrictions, file access, architecture or required runtime files may be responsible, even when the selected file exists. \(details)"
            case .timedOut:
                "The version command exceeded five seconds and was stopped."
            case .outputLimitExceeded:
                "The version command produced too much output and was stopped."
            case let .outputReadFailed(code):
                "The version command’s output could not be read (system error \(code))."
            case .terminationFailed:
                "The version process could not be confirmed stopped. Check Activity Monitor before trying again."
            }
        case let .unsuccessfulExit(code, wasSignalled, diagnostics):
            "The version command \(wasSignalled ? "ended with signal" : "exited with status") \(code). It may not support --version, or it may be blocked by missing files or macOS restrictions. \(diagnostics)"
        case let .unrecognizedVersion(diagnostics):
            "The command did not report a recognizable Wine version. \(diagnostics)"
        }
    }
}
