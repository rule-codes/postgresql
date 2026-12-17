#if Socket && !PostgresNIO && !os(Windows)
    internal import ISO_9075
    internal import ISO_9075_Call_Level_Interface
    internal import PostgreSQL_SQL
    internal import PostgreSQL_Wire

    extension PostgreSQL.Link {
        mutating func run(
            _ sql: Swift.String,
            values: [PostgreSQL.Wire.Value],
            notified: (PostgreSQL.Wire.Query.Event) -> Void = { _ in }
        ) async throws(PostgreSQL.Error) -> Outcome {
            var query = PostgreSQL.Wire.Query()
            let messages: [PostgreSQL.Wire.Frontend]
            do {
                messages = try query.extended(sql, values: values, results: .binary)
            } catch {
                throw PostgreSQL.Error(kind: .server, message: "\(error)", statement: sql)
            }
            try await send(messages)
            var outcome = Outcome()
            var failure: PostgreSQL.Error?
            while true {
                let message = try await receive()
                let event: PostgreSQL.Wire.Query.Event
                do {
                    event = try query.receive(message)
                } catch {
                    throw PostgreSQL.Error(kind: .closed, message: "the server sent \(error)", statement: sql)
                }
                switch event {
                case .columns(let columns): outcome.columns = columns
                case .row(let values): outcome.rows.append(values)
                case .complete(let tag): outcome.tag = tag
                case .failed(let fields): failure = PostgreSQL.Error(fields: fields, statement: sql)
                case .notification: notified(event)

                case .copyIn:
                    try await send([try Self.wire { () throws(PostgreSQL.Wire.Query.Failure) in try query.finish(failing: "COPY FROM STDIN is not supported") }])

                case .ready:
                    outcome.failure = failure
                    return outcome

                default: continue
                }
            }
        }

        static func wire<Value>(_ body: () throws(PostgreSQL.Wire.Query.Failure) -> Value) throws(PostgreSQL.Error) -> Value {
            do {
                return try body()
            } catch {
                throw PostgreSQL.Error(kind: .server, message: "\(error)")
            }
        }
    }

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
