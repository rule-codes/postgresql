internal import ISO_9075_Foundation
public import SQL

extension PostgreSQL {
    public struct Trigger<On: SQL.Table> {
        public let name: String
        public let timing: Timing
        public let events: [Event]
        public let level: Level
        public let function: PostgreSQL.Function

        public init(
            _ name: String,
            _ timing: Timing,
            _ events: [Event],
            level: Level = .row,
            executing function: PostgreSQL.Function
        ) {
            precondition(!name.isEmpty, "a trigger needs a name")
            precondition(!events.isEmpty, "a trigger fires on at least one event")
            self.name = name
            self.timing = timing
            self.events = events
            self.level = level
            self.function = function
        }
    }
}

extension PostgreSQL.Trigger: Sendable {}

extension PostgreSQL.Trigger: Hashable {}

extension PostgreSQL.Trigger {
    public func create(_ creation: PostgreSQL.Creation = .create) -> SQL.Expression<()> {
        SQL.Expression(
            "\(raw: creation.keyword) TRIGGER \(quote: name) \(raw: timing.rawValue) \(events.map(\.queryFragment).joined(separator: " OR ")) ON \(On.self) FOR EACH \(raw: level.rawValue) EXECUTE FUNCTION \(function.reference)()"
        )
    }

    public func drop(
        _ existence: PostgreSQL.Existence = .rejected,
        _ dependence: PostgreSQL.Dependence = .restrict
    ) -> SQL.Expression<()> {
        SQL.Expression("DROP TRIGGER \(raw: existence.exists)\(quote: name) ON \(On.self)\(raw: dependence.suffix)")
    }
}
