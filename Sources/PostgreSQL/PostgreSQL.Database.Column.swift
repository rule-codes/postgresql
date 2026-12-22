#if Socket && !os(Windows)
    public import ISO_9075_Call_Level_Interface
    public import ISO_9075_Information_Schema
    public import PostgreSQL_SQL

    extension PostgreSQL.Database {
        public func schema() async throws(ISO.`9075`.Error) -> ISO.`9075`.Schema {
            let rows = try await read { (connection: borrowing PostgreSQL.Connection) throws(ISO.`9075`.Error) -> [Column] in
                try connection.fetchAll(
                    """
                    SELECT CAST(c.table_name AS TEXT), CAST(c.column_name AS TEXT), CAST(c.data_type AS TEXT), CAST(c.is_nullable AS TEXT),
                        CAST(c.udt_name AS TEXT)
                    FROM information_schema.columns AS c JOIN information_schema.tables AS t
                        ON t.table_schema = c.table_schema AND t.table_name = c.table_name
                    WHERE c.table_schema = current_schema() AND t.table_type = 'BASE TABLE'
                    ORDER BY c.table_name, c.ordinal_position
                    """
                ) { row throws(ISO.`9075`.Error) -> Column in
                    guard case .text(let table) = try row.value(at: 0), case .text(let name) = try row.value(at: 1),
                        case .text(let type) = try row.value(at: 2), case .text(let nullable) = try row.value(at: 3),
                        case .text(let underlying) = try row.value(at: 4)
                    else { throw .decoding("an information_schema.columns row") }
                    let kind = type == "USER-DEFINED" ? Self.kind(underlying) : Self.kind(type)
                    return Column(table: table, column: ISO.`9075`.Schema.Column(name: name, kind: kind, nullable: nullable == "YES"))
                }
            }
            var tables: [String: [ISO.`9075`.Schema.Column]] = [:]
            var order: [String] = []
            for row in rows {
                if tables[row.table] == nil { order.append(row.table) }
                tables[row.table, default: []].append(row.column)
            }
            return ISO.`9075`.Schema(tables: order.map { ISO.`9075`.Schema.Table(name: $0, columns: tables[$0] ?? []) })
        }

        struct Column: Sendable {
            let table: String
            let column: ISO.`9075`.Schema.Column
        }

        static func kind(_ type: String) -> ISO.`9075`.Value.Kind? {
            switch type {
            case "smallint", "integer", "bigint": .int
            case "boolean": .bool
            case "double precision", "real": .double
            case "text", "character varying", "character", "citext": .text
            case "bytea": .blob
            case "timestamp with time zone", "timestamp without time zone": .timestamp
            case "uuid": .uuid
            case "numeric": .decimal
            case "json", "jsonb": .json
            default: nil
            }
        }
    }
#endif
