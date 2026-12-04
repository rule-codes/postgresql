extension PostgreSQL.Window {
    /// The rows a window frame leaves out.
    public enum Exclusion: Sendable, Hashable, CaseIterable {
        case currentRow
        case group
        case ties
        case noOthers
    }
}

extension PostgreSQL.Window.Exclusion {
    var clause: String {
        switch self {
        case .currentRow: "EXCLUDE CURRENT ROW"
        case .group: "EXCLUDE GROUP"
        case .ties: "EXCLUDE TIES"
        case .noOthers: "EXCLUDE NO OTHERS"
        }
    }
}
