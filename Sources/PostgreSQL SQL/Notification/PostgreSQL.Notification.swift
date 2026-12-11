internal import ISO_9075
public import SQL

extension PostgreSQL {
    public enum Notification {}
}

extension PostgreSQL.Notification {
    public static func unlisten() -> SQL.Expression<()> {
        SQL.Expression("UNLISTEN *")
    }
}
