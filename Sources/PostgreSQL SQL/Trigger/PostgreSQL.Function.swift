internal import ISO_9075_2
public import SQL

extension PostgreSQL {
    public struct Function {
        let identifier: PostgreSQL.Identifier
        public let schema: String?

        public init(_ name: PostgreSQL.Identifier, schema: String? = nil) {
            self.identifier = name
            self.schema = schema
        }
    }
}

extension PostgreSQL.Function: Sendable {}

extension PostgreSQL.Function: Hashable {}

extension PostgreSQL.Function {
    public var name: String { identifier.text }

    var reference: ISO.`9075`.`2`.Fragment {
        schema.map { schema -> ISO.`9075`.`2`.Fragment in "\(quote: schema).\(quote: name)" } ?? "\(quote: name)"
    }

    public func create(_ creation: PostgreSQL.Creation = .replace, body: String) -> SQL.Expression<()> {
        let tag = Self.tag(for: body)
        return SQL.Expression(
            "\(raw: creation.keyword) FUNCTION \(reference)() RETURNS trigger LANGUAGE plpgsql AS \(raw: tag)\n\(raw: body)\n\(raw: tag)"
        )
    }

    static func tag(for body: String) -> String {
        var tag = "$function$"
        var number = 0
        while body.contains(tag) {
            number &+= 1
            tag = "$function_\(number)$"
        }
        return tag
    }

    public func drop(
        missing: PostgreSQL.Handling = .rejected,
        _ dependence: PostgreSQL.Dependence = .restrict
    ) -> SQL.Expression<()> {
        SQL.Expression("DROP FUNCTION \(raw: missing.exists)\(reference)()\(raw: dependence.suffix)")
    }
}
