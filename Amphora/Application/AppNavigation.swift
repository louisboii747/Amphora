import Observation

@MainActor
@Observable
final class AppNavigation {
    private(set) var destination: AppDestination = .library

    var selection: AppDestination? {
        get { destination }
        set {
            if let newValue {
                select(newValue)
            }
        }
    }

    func select(_ destination: AppDestination) {
        self.destination = destination
    }
}
