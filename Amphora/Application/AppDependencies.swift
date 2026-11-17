@MainActor
final class AppDependencies {
    let navigation: AppNavigation

    init(navigation: AppNavigation = AppNavigation()) {
        self.navigation = navigation
    }
}
