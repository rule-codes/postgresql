#if Socket && !os(Windows)
    internal import Async_Lifecycle
    internal import Byte
    internal import ISO_9075_2
    internal import ISO_9075_3
    internal import PostgreSQL_SQL
    internal import PostgreSQL_Wire
    internal import Socket
    internal import Stream
    internal import TLS

    extension PostgreSQL {
        struct Link: ~Copyable {
            var messages: Incoming

            var writer: Writer

            var process: Int32 = 0

            var key: [Byte] = []

            init(reader: consuming Reader, writer: consuming Writer) {
                self.messages = Stream.Messages(reader, Decoder(phase: .messages), limit: Self.limit)
                self.writer = writer
            }
        }
    }

    extension PostgreSQL.Link {
        typealias Reader = Either<Socket.Reader, TLS.Reader<Stream.Prefixed<Socket.Reader>>>

        typealias Writer = Either<Socket.Writer, TLS.Writer<Socket.Writer>>

        typealias Incoming = Stream.Messages<Reader, Decoder>
    }

    extension PostgreSQL.Link {
        static let limit: Cardinal = 1_073_741_824

        static let bytes = Int(clamping: limit)

        mutating func send(_ messages: [PostgreSQL.Wire.Frontend]) async throws(PostgreSQL.Error) {
            guard messages.allSatisfy({ $0.fits(in: Self.bytes) }) else {
                throw PostgreSQL.Error(kind: .value, message: "a message to the server holds at most \(Self.bytes) bytes")
            }
            var bytes: [Byte] = []
            for message in messages { PostgreSQL.Wire.Frontend.serialize(message, into: &bytes) }
            try await Self.write(bytes, to: &writer)
        }

        mutating func receive() async throws(PostgreSQL.Error) -> PostgreSQL.Wire.Backend {
            let message: PostgreSQL.Wire.Backend?
            do throws(Incoming.Failure) {
                message = try await messages.next()
            } catch {
                if case .below(let failure) = error, Self.isCancelled(failure) {
                    throw PostgreSQL.Error(kind: .cancelled, message: "the task was cancelled")
                }
                throw PostgreSQL.Error(kind: .closed, message: "reading from the server failed: \(error)")
            }
            guard let message else {
                throw PostgreSQL.Error(kind: .closed, message: "the server closed the connection")
            }
            return message
        }

        consuming func close() async {
            var writer = writer
            do throws(PostgreSQL.Error) {
                var bytes: [Byte] = []
                PostgreSQL.Wire.Frontend.serialize(.terminate, into: &bytes)
                try await Self.write(bytes, to: &writer)
            } catch {}
            await writer.close()
            await messages.surrender().close()
        }

        static func write(_ bytes: [Byte], to writer: inout Writer) async throws(PostgreSQL.Error) {
            do throws(Either<Socket.Failure, TLS.Failure<Socket.Failure>>) {
                try await writer.write(bytes.span)
            } catch {
                throw PostgreSQL.Error(kind: .closed, message: "writing to the server failed: \(error)")
            }
        }

        private static func isCancelled(_ failure: Either<Socket.Failure, TLS.Failure<Socket.Failure>>) -> Bool {
            switch failure {
            case .left(.left(.cancelled)), .right(.left(.left(.cancelled))): true
            default: false
            }
        }
    }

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
            var outcome = Outcome()
            do throws(PostgreSQL.Error) {
                try await send(messages)
            } catch {
                guard error.kind == .value else { throw error }
                outcome.failure = error
                outcome.failure?.statement = sql
                return outcome
            }
            var failure: PostgreSQL.Error?
            while true {
                let message = try await receive()
                let event: PostgreSQL.Wire.Query.Event
                do throws(PostgreSQL.Wire.Query.Failure) {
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
                    try await send([try Self.wire { () throws(PostgreSQL.Wire.Query.Failure) in try query.finish(failing: "COPY FROM STDIN is not supported") }, .sync])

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
#endif
