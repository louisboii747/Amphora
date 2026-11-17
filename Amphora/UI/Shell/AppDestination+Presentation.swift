import SwiftUI

extension AppDestination {
    var title: String {
        switch self {
        case .library: "Library"
        case .bottles: "Bottles"
        case .settings: "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .library: "gamecontroller"
        case .bottles: "shippingbox"
        case .settings: "gearshape"
        }
    }

    var keyboardShortcut: KeyEquivalent {
        switch self {
        case .library: "1"
        case .bottles: "2"
        case .settings: "3"
        }
    }
}
