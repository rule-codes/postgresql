internal import Byte
internal import IETF_RFC_9562
public import ISO_9075_2
internal import Time

extension PostgreSQL: ISO.`9075`.`2`.Dialect {
    public func placeholder(_ position: Ordinal) -> String { "$\(position)" }

    public func literal(_ value: ISO.`9075`.`2`.Value) throws(ISO.`9075`.`2`.Value.Failure) -> String {
        switch value {
        case .timestamp(let instant):
            "TIMESTAMPTZ " + ISO.`9075`.`2`.Literal.character(try ISO.`9075`.`2`.Literal.timestamp(instant) + "+00")

        case .blob(let bytes):
            ISO.`9075`.`2`.Literal.character(
                "\\x"
                    + bytes.map { byte in
                        let hex = String(byte.bitPattern, radix: 16)
                        return hex.count == 1 ? "0" + hex : hex
                    }.joined()
            ) + "::BYTEA"

        case .array(let values, let kind):
            "ARRAY[" + (try values.map { value throws(ISO.`9075`.`2`.Value.Failure) in try literal(value) }).joined(separator: ", ") + "]::"
                + typeName(kind) + "[]"

        default:
            try value.literal
        }
    }

    public var roundOpen: String { "CAST(" }

    public var roundClose: String { " AS DOUBLE PRECISION)" }

    public var roundOperandOpen: String { "CAST(" }

    public var roundOperandClose: String { " AS NUMERIC)" }

    public var roundPrecisionOpen: String { "CAST(" }

    public var roundPrecisionClose: String { " AS INTEGER)" }

    public var binaryLargeObject: String { "BYTEA" }

    public var caseInsensitiveLike: String { "ILIKE" }

    public var caseFoldOpen: String { "" }

    public var caseFoldClose: String { "" }

    public var dayStartOpen: String { "date_trunc('day', " }

    public var dayStartClose: String { ", 'UTC')" }

    public var dayAddClose: String { " * INTERVAL '24 hours')" }

}

extension PostgreSQL {
    private func typeName(_ kind: ISO.`9075`.`2`.Value.Kind) -> String {
        switch kind {
        case .bool: Bool.declaration.name
        case .int: Int64.declaration.name
        case .double: Double.declaration.name
        case .text: String.declaration.name
        case .blob: [Byte].declaration.name
        case .timestamp: Time.Instant.declaration.name
        case .uuid: IETF.RFC.`9562`.UUID.declaration.name
        case .decimal: "NUMERIC"
        case .json: "JSONB"
        }
    }
}
