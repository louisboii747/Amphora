enum AppDestination: String, CaseIterable, Identifiable, Sendable {
    case library
    case bottles
    case settings

    var id: String { rawValue }
}
