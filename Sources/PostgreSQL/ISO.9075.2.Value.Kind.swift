#if Socket && !os(Windows)
    internal import ISO_9075_2

    extension ISO.`9075`.`2`.Value.Kind {
        init?(information type: String) {
            switch type {
            case "smallint", "integer", "bigint": self = .int
            case "boolean": self = .bool
            case "double precision", "real": self = .double
            case "text", "character varying", "character", "citext": self = .text
            case "bytea": self = .blob
            case "timestamp with time zone", "timestamp without time zone": self = .timestamp
            case "uuid": self = .uuid
            case "numeric": self = .decimal
            case "json", "jsonb": self = .json
            default: return nil
            }
        }
    }
#endif
