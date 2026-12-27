#if Socket && !os(Windows)
    internal import PostgreSQL_SQL
    internal import ISO_9075_3

    extension PostgreSQL.Database.Engine {
        nonisolated(nonsending) func run<Value, Thrown: Swift.Error>(
            begin: ISO.`9075`.`2`.Fragment?,
            end: ISO.`9075`.`2`.Fragment?,
            _ body: sending (borrowing PostgreSQL.Connection) throws(Thrown) -> sending Value
        ) async throws(PostgreSQL.Database.Fault<Thrown>) -> sending Value {
            let lease: Lease
            do throws(PostgreSQL.Error) {
                lease = try await self.lease()
            } catch {
                throw .database(error)
            }
            return try await workers.lease().run(on: lease, begin: begin, end: end, body)
        }

        static func retries(_ error: PostgreSQL.Error, idle: Bool, began: Bool, unanswered: Bool) -> Bool {
            idle && began && unanswered && error.kind == .closed
        }
    }

    extension PostgreSQL.Database.Engine {
        static func pauses(for duration: Duration) async -> Bool {
            let clock = ContinuousClock()
            // The clock stops the process for an end past its last second, so a long time is waited out in parts.
            let part = Duration.seconds(1 << 32)
            var left = duration
            do {
                repeat {
                    let step = min(left, part)
                    try await clock.sleep(for: step)
                    left -= step
                } while left > .zero
                return true
            } catch {
                return false
            }
        }

        func stop(_ core: PostgreSQL.Connection.Core) async -> Bool {
            guard core.isAsking else { return true }
            let session = core.session
            let clock = ContinuousClock()
            let patience = configuration.timeout.cancel
            let asking = Task {
                do throws(PostgreSQL.Error) {
                    try await PostgreSQL.Link.cancel(configuration, process: session.process, key: session.key, io: io)
                    return true
                } catch {
                    return false
                }
            }
            let limit = Task {
                if await Self.pauses(for: patience) { asking.cancel() }
            }
            let isProcessed = await asking.value
            limit.cancel()
            let deadline = clock.now + patience
            while core.isAsking, clock.now < deadline, await Self.pauses(for: .milliseconds(10)) {}
            if core.isAsking { core.abandon() }
            return isProcessed
        }
    }
#endif
