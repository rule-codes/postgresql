internal import ISO_9075_2
public import SQL

extension PostgreSQL {
    public enum Notification {}
}

extension PostgreSQL.Notification {
    public static func unlisten() -> SQL.Expression<()> {
        Self.all
    }

    private static let all = SQL.Expression<()>("UNLISTEN *")
}
