#if Socket && !os(Windows)
    public import PostgreSQL_SQL
    public import ISO_9075_3
    internal import Byte
    internal import ISO_9075_2
    internal import Ownership
    internal import PostgreSQL_Wire
    internal import Stream

    extension PostgreSQL.Notification {
        public struct Stream<Payload>: AsyncSequence {
            let payloads: AsyncStream<Result<Swift.String, PostgreSQL.Error>>
            let channel: Channel<Payload>
            let heartbeat: PostgreSQL.Database.Heartbeat

            init(
                _ payloads: AsyncStream<Result<Swift.String, PostgreSQL.Error>>,
                channel: Channel<Payload>,
                heartbeat: PostgreSQL.Database.Heartbeat
            ) {
                self.payloads = payloads
                self.channel = channel
                self.heartbeat = heartbeat
            }
        }
    }

    extension PostgreSQL.Notification.Stream {
        public func makeAsyncIterator() -> Iterator {
            Iterator(payloads.makeAsyncIterator(), channel: channel, heartbeat: heartbeat)
        }
    }

    extension PostgreSQL.Database {
        @concurrent
        public func listen<Payload, Value: Sendable>(
            on channel: PostgreSQL.Notification.Channel<Payload>,
            consume: (PostgreSQL.Notification.Stream<Payload>) async throws(ISO.`9075`.`3`.Error) -> Value
        ) async throws(ISO.`9075`.`3`.Error) -> Value {
            var lease: Engine.Lease
            do throws(PostgreSQL.Error) {
                lease = try await engine.lease()
            } catch {
                throw .connection("\(error) while listening on \(channel.name)")
            }
            let session = lease.session
            session.breaks()
            defer { await lease.release() }
            guard var link = session.slot.take() else {
                throw .connection("the connection closed while listening on \(channel.name)")
            }
            let listening: PostgreSQL.Link.Outcome
            do throws(PostgreSQL.Error) {
                listening = try await link.run("LISTEN \(ISO.`9075`.`2`.Identifier(channel.name).delimited)", values: [])
            } catch {
                await link.close()
                throw .connection("\(error) while listening on \(channel.name)")
            }
            if let failure = listening.failure {
                await link.close()
                throw .connection("\(failure) while listening on \(channel.name)")
            }
            let heartbeat = Heartbeat(limit: configuration.timeout.statement)
            let (payloads, continuation) = AsyncStream<Result<Swift.String, PostgreSQL.Error>>.makeStream()
            let reader = Ownership.Slot(link.messages)
            let writer = Ownership.Slot(link.writer)
            let name = channel.name
            let reading = Task {
                if var messages = reader.take() {
                    continuation.yield(.failure(await Self.read(&messages, of: name, into: continuation, heartbeat)))
                    continuation.finish()
                    await messages.surrender().close()
                }
            }
            let beating = Task {
                if var writer = writer.take() {
                    var question: [Byte] = []
                    PostgreSQL.Wire.Frontend.serialize(.query("SELECT 1"), into: &question)
                    while await Engine.pauses(for: heartbeat.limit) {
                        heartbeat.asked()
                        do throws(PostgreSQL.Error) {
                            try await PostgreSQL.Link.write(question, to: &writer)
                        } catch {}
                        guard await Engine.pauses(for: heartbeat.limit) else { break }
                        if heartbeat.isWaiting {
                            heartbeat.silenced()
                            reading.cancel()
                            break
                        }
                    }
                    await writer.close()
                }
            }
            let result: Result<Value, ISO.`9075`.`3`.Error>
            do throws(ISO.`9075`.`3`.Error) {
                result = .success(try await consume(PostgreSQL.Notification.Stream(payloads, channel: channel, heartbeat: heartbeat)))
            } catch {
                result = .failure(error)
            }
            beating.cancel()
            reading.cancel()
            await beating.value
            await reading.value
            switch result {
            case .success(let value): return value
            case .failure(let error): throw error
            }
        }

        private static func read(
            _ messages: inout PostgreSQL.Link.Incoming,
            of name: Swift.String,
            into payloads: AsyncStream<Result<Swift.String, PostgreSQL.Error>>.Continuation,
            _ heartbeat: Heartbeat
        ) async -> PostgreSQL.Error {
            do throws(PostgreSQL.Link.Incoming.Failure) {
                while let message = try await messages.next() {
                    switch message {
                    case .notification(_, let notified, let payload) where notified == name: payloads.yield(.success(payload))
                    case .ready: heartbeat.answered()
                    default: continue
                    }
                }
                return PostgreSQL.Error(kind: .closed, message: "the server closed the connection")
            } catch {
                return PostgreSQL.Error(kind: .closed, message: "reading from the server failed: \(error)")
            }
        }
    }

    extension PostgreSQL.Notification.Stream: Swift.Sendable where Payload: Swift.Sendable {}
#endif
