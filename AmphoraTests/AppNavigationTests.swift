import Testing
@testable import Amphora

@MainActor
struct AppNavigationTests {
    @Test func startsInLibrary() {
        let navigation = AppNavigation()

        #expect(navigation.destination == .library)
        #expect(navigation.selection == .library)
    }

    @Test(arguments: AppDestination.allCases)
    func commandSelectionUpdatesSidebar(destination: AppDestination) {
        let navigation = AppNavigation()

        navigation.select(destination)

        #expect(navigation.destination == destination)
        #expect(navigation.selection == destination)
    }

    @Test(arguments: AppDestination.allCases)
    func sidebarSelectionUpdatesDestination(destination: AppDestination) {
        let navigation = AppNavigation()

        navigation.selection = destination

        #expect(navigation.destination == destination)
    }

    @Test func deselectingSidebarKeepsCurrentDestination() {
        let navigation = AppNavigation()
        navigation.select(.bottles)

        navigation.selection = nil

        #expect(navigation.destination == .bottles)
        #expect(navigation.selection == .bottles)
    }

    @Test func settingsCanBeVisitedAndLeftWithoutResettingNavigation() {
        let navigation = AppNavigation()

        navigation.select(.bottles)
        navigation.select(.settings)
        navigation.selection = .library

        #expect(navigation.destination == .library)
    }

    @Test func containerUsesInjectedNavigation() {
        let navigation = AppNavigation()
        let dependencies = AppDependencies(navigation: navigation)

        dependencies.navigation.select(.settings)

        #expect(dependencies.navigation === navigation)
        #expect(navigation.destination == .settings)
    }

    @Test func containersDoNotShareNavigation() {
        let first = AppDependencies()
        let second = AppDependencies()

        first.navigation.select(.bottles)

        #expect(second.navigation.destination == .library)
    }
}
