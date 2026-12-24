public import ISO_9075_2
public import SQL

extension PostgreSQL {
    public struct Trigger<On: SQL.Table> {
        public let name: String
        public let timing: Timing
        public let events: [Event]
        public let level: Level
        public let condition: ISO.`9075`.`2`.Fragment?
        public let function: PostgreSQL.Function

        public init(
            _ name: String,
            _ timing: Timing,
            _ events: [Event],
            level: Level = .row,
            when condition: ISO.`9075`.`2`.Fragment? = nil,
            executing function: PostgreSQL.Function
        ) {
            precondition(!name.isEmpty, "a trigger needs a name")
            precondition(name.utf8.count <= 63, "PostgreSQL truncates trigger names beyond 63 bytes: \(name)")
            precondition(!events.isEmpty, "a trigger fires on at least one event")
            precondition(level == .statement || !events.contains(.truncate), "TRUNCATE fires only FOR EACH STATEMENT")
            precondition(condition == nil || timing != .insteadOf, "an INSTEAD OF trigger takes no WHEN")
            self.name = name
            self.timing = timing
            self.events = events
            self.level = level
            self.condition = condition
            self.function = function
        }
    }
}

extension PostgreSQL.Trigger: Sendable {}

extension PostgreSQL.Trigger: Hashable {}

extension PostgreSQL.Trigger {
    public func create(_ creation: PostgreSQL.Creation = .create) -> SQL.Expression<()> {
        let when: ISO.`9075`.`2`.Fragment = condition.map { " WHEN (\($0))" } ?? ""
        return SQL.Expression(
            "\(raw: creation.keyword) TRIGGER \(quote: name) \(raw: timing.rawValue) \(events.map(\.fragment).joined(separator: " OR ")) ON \(On.self) FOR EACH \(raw: level.rawValue)\(when) EXECUTE FUNCTION \(function.reference)()"
        )
    }

    public func drop(
        missing: PostgreSQL.Handling = .rejected,
        _ dependence: PostgreSQL.Dependence = .restrict
    ) -> SQL.Expression<()> {
        SQL.Expression("DROP TRIGGER \(raw: missing.exists)\(quote: name) ON \(On.self)\(raw: dependence.suffix)")
    }
}
