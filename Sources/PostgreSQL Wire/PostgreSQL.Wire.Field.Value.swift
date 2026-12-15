extension PostgreSQL.Wire.Field {
    public struct Value: Sendable, Hashable {
        public var field: PostgreSQL.Wire.Field
        public var text: String

        public init(_ field: PostgreSQL.Wire.Field, _ text: String) {
            self.field = field
            self.text = text
        }
    }
}

extension Swift.Array where Element == PostgreSQL.Wire.Field.Value {
    public subscript(field: PostgreSQL.Wire.Field) -> String? {
        first { $0.field == field }?.text
    }
}
