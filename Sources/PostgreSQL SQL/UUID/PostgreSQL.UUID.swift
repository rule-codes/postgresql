internal import ISO_9075_Foundation
public import IETF_RFC_4122
public import SQL

extension PostgreSQL {
    public enum UUID {}
}

extension PostgreSQL.UUID {
    public static func random() -> some SQL.Query.Expression<IETF.RFC.`4122`.UUID> {
        SQL.Expression("gen_random_uuid()", as: IETF.RFC.`4122`.UUID.self)
    }

    public static func v4() -> some SQL.Query.Expression<IETF.RFC.`4122`.UUID> {
        SQL.Expression("uuidv4()", as: IETF.RFC.`4122`.UUID.self)
    }

    public static func v7() -> some SQL.Query.Expression<IETF.RFC.`4122`.UUID> {
        SQL.Expression("uuidv7()", as: IETF.RFC.`4122`.UUID.self)
    }

    public static func v7(shift: String) -> some SQL.Query.Expression<IETF.RFC.`4122`.UUID> {
        SQL.Expression("uuidv7(\(text: shift)::interval)", as: IETF.RFC.`4122`.UUID.self)
    }
}
