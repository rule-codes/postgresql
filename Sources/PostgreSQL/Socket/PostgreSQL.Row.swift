#if Socket && !os(Windows)
    public import PostgreSQL_SQL
    internal import Byte
    public import ISO_9075_Call_Level_Interface
    internal import PostgreSQL_Wire

    extension PostgreSQL {
        public struct Row: ISO.`9075`.Row, Sendable {
            let fields: [PostgreSQL.Wire.Column]
            let values: [[Byte]?]
        }
    }

    extension PostgreSQL.Row {
        public var columns: [Swift.String] { fields.map(\.name) }

        public func value(at position: Ordinal) throws(ISO.`9075`.Error) -> ISO.`9075`.Value {
            let index: Int
            do throws(Ordinal.Error) {
                index = try Int(position)
            } catch {
                throw .decoding("no column \(position)")
            }
            guard fields.indices.contains(index), values.indices.contains(index) else { throw .decoding("no column \(index)") }
            let field = fields[index]
            guard let bytes = values[index] else { return .null }
            guard Self.isReadable(field.kind) else {
                throw .decoding(
                    "column \(index) (\(field.name)) has type \(field.kind.oid), whose binary form is no text; cast it to text"
                )
            }
            do {
                return try PostgreSQL.Wire.Value(kind: field.kind, format: field.format, bytes: bytes).value
            } catch {
                throw .decoding("column \(index) (\(field.name)): \(error)")
            }
        }

        static let readable: Set<PostgreSQL.Wire.Kind> = [
            .bool, .int2, .int4, .int8, .oid, .float4, .float8, .numeric, .bytea, .timestamp, .timestamptz, .date, .uuid,
            .json, .jsonb, .text, .varchar, .bpchar, .name, .tsvector, .tsquery,
        ]

        static func isReadable(_ kind: PostgreSQL.Wire.Kind) -> Bool {
            if kind.oid >= 1 << 14 || readable.contains(kind) { return true }
            guard let element = PostgreSQL.Wire.Kind.Array.element(of: kind) else { return false }
            return readable.contains(element)
        }
    }

    extension PostgreSQL.Row: Swift.Equatable {}
    extension PostgreSQL.Row: Swift.Hashable {}
#endif
