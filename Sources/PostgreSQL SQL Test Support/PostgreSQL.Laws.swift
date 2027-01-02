internal import ISO_9075_2_Test_Support
public import PostgreSQL_SQL
internal import PostgreSQL_Wire
public import SQL

extension PostgreSQL {
    public enum Laws {}
}

extension PostgreSQL.Laws {
    public static func declares<Value: PostgreSQL.Declarable>(_: Value.Type) -> Bool {
        !Value.declaration.name.isEmpty && Value?.declaration == Value.declaration
    }

    public static func collects<Value: PostgreSQL.Collection>(_ value: Value) -> Bool {
        switch value.parameter {
        case .array: true
        case .null: Value?.none.parameter == .null
        default: false
        }
    }

    public static func indexes<Row: SQL.Table, Value: PostgreSQL.Search.Document>(
        _ table: Row.Type,
        on column: KeyPath<Row.Definition, SQL.Columns.Stored<Row, Value>>,
        as name: String
    ) -> Bool {
        written(Row.index(name: name, on: column).fragment).contains(#"CREATE INDEX "\#(name)" ON "#)
    }

    public static func indexes<Row: SQL.Table, Value: PostgreSQL.JSON.Document>(
        _ table: Row.Type,
        on column: KeyPath<Row.Definition, SQL.Columns.Stored<Row, Value>>,
        as name: String
    ) -> Bool {
        let statement = written(Row.index(name: name, on: column).fragment)
        return statement.contains(#"CREATE INDEX "\#(name)" ON "#) && statement.contains(" USING GIN ")
    }

    private static func written(_ fragment: ISO.`9075`.`2`.Fragment) -> String {
        do {
            return try PostgreSQL().render(fragment).sql
        } catch {
            return ""
        }
    }
}
