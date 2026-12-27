#if Socket && !os(Windows)
    public import PostgreSQL_SQL
    public import ISO_9075_3
    internal import Byte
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
                listening = try await link.run("LISTEN \"\(channel.name)\"", values: [])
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
                guard var messages = reader.take() else { return }
                while true {
                    let message: PostgreSQL.Wire.Backend?
                    do throws(PostgreSQL.Link.Incoming.Failure) {
                        message = try await messages.next()
                    } catch {
                        continuation.yield(.failure(PostgreSQL.Error(kind: .closed, message: "reading from the server failed: \(error)")))
                        break
                    }
                    switch message {
                    case nil:
                        continuation.yield(.failure(PostgreSQL.Error(kind: .closed, message: "the server closed the connection")))

                    case .notification(_, let notified, let payload) where notified == name:
                        continuation.yield(.success(payload))
                        continue

                    case .ready:
                        heartbeat.answered()
                        continue

                    default: continue
                    }
                    break
                }
                continuation.finish()
                await messages.surrender().close()
            }
            let beating = Task {
                guard var writer = writer.take() else { return }
                var question: [Byte] = []
                PostgreSQL.Wire.Frontend.serialize(.query("SELECT 1"), into: &question)
                while !Task.isCancelled {
                    guard await Engine.pauses(for: heartbeat.limit) else { break }
                    heartbeat.asked()
                    do throws(PostgreSQL.Error) {
                        try await PostgreSQL.Link.write(question, to: &writer)
                    } catch {
                        break
                    }
                    guard await Engine.pauses(for: heartbeat.limit) else { break }
                    if heartbeat.isWaiting {
                        heartbeat.silenced()
                        reading.cancel()
                        break
                    }
                }
                await writer.close()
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
    }

    extension PostgreSQL.Notification.Stream: Swift.Sendable where Payload: Swift.Sendable {}
#endif
