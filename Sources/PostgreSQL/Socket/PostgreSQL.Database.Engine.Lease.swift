#if Socket && !os(Windows)
    internal import PostgreSQL_SQL
    internal import Pool
    internal import Pool_Bounded
    internal import SQL
    internal import Synchronization

    extension PostgreSQL.Database.Engine {
        struct Lease: ~Copyable {
            let session: PostgreSQL.Session
            let idle: Bool
            let engine: PostgreSQL.Database.Engine
            var loan: Pool.Bounded<PostgreSQL.Session?>.Loan?
        }
    }

    extension PostgreSQL.Database.Engine.Lease {
        mutating func release() async {
            guard var loan = loan.take() else { return }
            guard session.isBroken || engine.closed.load(ordering: .acquiring) else {
                loan.release()
                return
            }
            loan.resource = nil
            loan.discard()
            await session.close()
        }
    }

    extension PostgreSQL.Database.Engine {
        nonisolated(nonsending) func lease() async throws(PostgreSQL.Error) -> Lease {
            guard !closed.load(ordering: .acquiring) else {
                throw PostgreSQL.Error(kind: .closed, message: "the database is closed")
            }
            guard !Task.isCancelled else {
                throw PostgreSQL.Error(kind: .cancelled, message: "the task was cancelled")
            }
            let timeout = configuration.timeout.acquire
            var lent: Pool.Bounded<PostgreSQL.Session?>.Loan?
            let failure: Pool.Lifecycle.Error? = await observers.waits.measure {
                do throws(Pool.Lifecycle.Error) {
                    lent = try await pool.acquire(within: timeout, clock: clock)
                    return nil
                } catch {
                    return error
                }
            }
            switch failure {
            case nil: break
            case .timeout: throw PostgreSQL.Error(kind: .timeout, message: "no connection came free in \(timeout)")
            case .cancelled: throw PostgreSQL.Error(kind: .cancelled, message: "the task was cancelled")
            case .shutdown, .creationFailed: throw PostgreSQL.Error(kind: .closed, message: "the database is closed")
            }
            guard var loan = lent.take() else {
                preconditionFailure("an acquisition without a failure lends a slot")
            }
            if let session = loan.resource {
                return Lease(session: session, idle: true, engine: self, loan: loan)
            }
            do throws(PostgreSQL.Error) {
                let session = try await open()
                loan.resource = session
                return Lease(session: session, idle: false, engine: self, loan: loan)
            } catch {
                loan.discard()
                throw error
            }
        }

        func open() async throws(PostgreSQL.Error) -> PostgreSQL.Session {
            let (configuration, io) = (configuration, io)
            let limit = configuration.timeout.connect
            let outcome = await withTaskGroup(of: Result<PostgreSQL.Session, PostgreSQL.Error>?.self) { group in
                group.addTask {
                    do throws(PostgreSQL.Error) {
                        return .success(PostgreSQL.Session(try await PostgreSQL.Link.open(configuration, io: io)))
                    } catch {
                        return .failure(error)
                    }
                }
                group.addTask {
                    do { try await ContinuousClock().sleep(for: limit) } catch { return nil }
                    return .failure(PostgreSQL.Error(kind: .timeout, message: "connecting took longer than \(limit)"))
                }
                var first: Result<PostgreSQL.Session, PostgreSQL.Error>?
                while let next = await group.next() {
                    guard let next else { continue }
                    if first == nil {
                        first = next
                        group.cancelAll()
                    } else if case .success(let late) = next {
                        await late.close()
                    }
                }
                return first
            }
            guard let outcome else { throw PostgreSQL.Error(kind: .cancelled, message: "the task was cancelled") }
            return try outcome.get()
        }
    }
#endif
