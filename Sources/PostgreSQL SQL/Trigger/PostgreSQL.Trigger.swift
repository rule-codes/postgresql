public import ISO_9075_2
public import SQL

extension PostgreSQL {
    public struct Trigger<On: SQL.Table> {
        let identifier: PostgreSQL.Identifier
        public let timing: Timing
        public let events: [Event]
        public let level: Level
        public let condition: ISO.`9075`.`2`.Fragment?
        public let function: PostgreSQL.Function

        public init(
            _ name: PostgreSQL.Identifier,
            _ timing: Timing,
            _ events: [Event],
            level: Level = .row,
            when condition: ISO.`9075`.`2`.Fragment? = nil,
            executing function: PostgreSQL.Function
        ) {
            self.identifier = name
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
    public var name: String { identifier.text }

    public func create(_ creation: PostgreSQL.Creation = .create) -> SQL.Expression<()> {
        let when: ISO.`9075`.`2`.Fragment = condition.map { " WHEN (\($0))" } ?? ""
        return SQL.Expression(
            "\(raw: creation.keyword) TRIGGER \(quote: name) \(raw: timing.rawValue) \(events.map({ $0.fragment }).joined(separator: " OR ")) ON \(On.self) FOR EACH \(raw: level.rawValue)\(when) EXECUTE FUNCTION \(function.reference)()"
        )
    }

    public func drop(
        missing: PostgreSQL.Handling = .rejected,
        _ dependence: PostgreSQL.Dependence = .restrict
    ) -> SQL.Expression<()> {
        SQL.Expression("DROP TRIGGER \(raw: missing.exists)\(quote: name) ON \(On.self)\(raw: dependence.suffix)")
    }
}
