@MainActor
final class AppDependencies {
    let navigation: AppNavigation
    let runtimeSelection: WineRuntimeSelection

    init(navigation: AppNavigation = AppNavigation(), runtimeDetector: WineRuntimeDetector = WineRuntimeDetector()) {
        self.navigation = navigation
        runtimeSelection = WineRuntimeSelection { url in
            try await runtimeDetector.validate(url)
        }
    }
}
