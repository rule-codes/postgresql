#if Socket && !PostgresNIO && !os(Windows)
    internal import Async_Lifecycle
    internal import Byte
    internal import PostgreSQL_SQL
    internal import PostgreSQL_Wire
    internal import Socket
    internal import Stream
    internal import TLS

    extension PostgreSQL {
        struct Link: ~Copyable {
            typealias Reader = Either<Socket.Reader, TLS.Reader<Stream.Prefixed<Socket.Reader>>>

            typealias Writer = Either<Socket.Writer, TLS.Writer<Socket.Writer>>

            var messages: Stream.Messages<Reader, Decoder>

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
        static let bytes = 1 << 30

        static let limit = Cardinal(UInt(bytes))

        mutating func send(_ messages: [PostgreSQL.Wire.Frontend]) async throws(PostgreSQL.Error) {
            var bytes: [Byte] = []
            for message in messages { PostgreSQL.Wire.Frontend.serialize(message, into: &bytes) }
            do {
                try await writer.write(bytes.span)
            } catch {
                throw PostgreSQL.Error(kind: .closed, message: "writing to the server failed: \(error)")
            }
        }

        mutating func receive() async throws(PostgreSQL.Error) -> PostgreSQL.Wire.Backend {
            let message: PostgreSQL.Wire.Backend?
            do {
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
            do {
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
#endif
