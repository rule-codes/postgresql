#if Socket && !os(Windows)
    internal import ISO_9075
    internal import ISO_9075_Call_Level_Interface
    internal import PostgreSQL_Wire
    internal import PostgreSQL_SQL

    extension PostgreSQL.Wire.Value {
        static func bound(_ rendering: ISO.`9075`.Rendering) throws(ISO.`9075`.Error) -> [PostgreSQL.Wire.Value] {
            var values: [PostgreSQL.Wire.Value] = []
            values.reserveCapacity(rendering.values.count)
            for value in rendering.values {
                do {
                    values.append(try PostgreSQL.Wire.Value(value))
                } catch {
                    throw .binding(error)
                }
            }
            return values
        }
    }
#endif
