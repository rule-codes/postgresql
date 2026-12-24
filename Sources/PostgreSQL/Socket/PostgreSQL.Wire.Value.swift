#if Socket && !os(Windows)
    internal import ISO_9075_2
    internal import ISO_9075_3
    internal import PostgreSQL_Wire
    internal import PostgreSQL_SQL

    extension PostgreSQL.Wire.Value {
        static func bound(_ rendering: ISO.`9075`.`2`.Rendering) throws(ISO.`9075`.`3`.Error) -> [PostgreSQL.Wire.Value] {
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
