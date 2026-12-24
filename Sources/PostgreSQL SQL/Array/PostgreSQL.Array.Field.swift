internal import ISO_9075_2

extension PostgreSQL.Array {
    struct Field: Equatable {
        let value: ISO.`9075`.`2`.Value
    }
}

extension PostgreSQL.Array.Field {
    static var null: Self { Self(value: .null) }

    static func text(_ text: String) -> Self { Self(value: .text(text)) }
}
