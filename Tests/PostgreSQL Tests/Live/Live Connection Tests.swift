#if Socket && !os(Windows)
    import Cardinal
    import Foundation
    import ISO_9075_2
    import ISO_9075_3
    @testable import PostgreSQL
    import PostgreSQL_Proxy
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import PostgreSQL_Wire
    import SQL
    import Synchronization
    import Standard_Library_Extensions_Test_Support
    import Testing

    extension `Live Tests` {
        @Suite(.serialized, .hang, .postgreSQL(setUp: Fixtures.schema))
        struct `Live connections` {
            typealias Score = Fixtures.Score

            var database: PostgreSQL.Database { get throws(PostgreSQL.Error) { try PostgreSQL.Test.Database.database } }

            @Test func `a cursor of no rows per batch is refused`() async throws {
                await #expect(throws: ISO.`9075`.`3`.Error.execution("a cursor fetches at least one row per batch")) {
                    try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                        var cursor = try Score.cursor(connection, batch: 0)
                        _ = try cursor.next()
                    }
                }
            }

            @Test func `a cursor that is closed twice gives nothing more`() async throws {
                _ = try await database.execute(#"INSERT INTO "scores" ("player", "points") VALUES ('a', 1), ('b', 2), ('c', 3)"#)
                let read = try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                    var cursor = try Score.order(by: \.points).select(\.points).cursor(connection, batch: 2)
                    let first = try cursor.next()
                    try cursor.close()
                    try cursor.close()
                    return [first, try cursor.next()]
                }
                #expect(read == [1, nil])
                _ = try await database.execute(#"DELETE FROM "scores""#)
            }

            @Test func `a row that a cursor cannot decode names the cursor`() async throws {
                let error = await #expect(throws: ISO.`9075`.`3`.Error.self) {
                    try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                        var cursor = try connection.cursor("SELECT 'a'", batch: 1) { row throws(SQL.Query.Decoding.Error) in try Int(decoder: &row) }
                        _ = try cursor.next()
                    }
                }
                #expect("\(String(describing: error))".contains("in cursor cursor_"), "\(String(describing: error))")
            }

            @Test func `an empty statement has no rows and changes none`() async throws {
                let answer = try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                    (try connection.fetchAll("") { row throws(ISO.`9075`.`3`.Error) in row.columns }, try connection.execute(""))
                }
                #expect(answer.0.isEmpty)
                #expect(answer.1 == .zero)
            }

            @Test func `an error that is not of the connection keeps its reason`() async throws {
                let error = try await database.read { connection throws(ISO.`9075`.`3`.Error) in connection.failure(of: .decoding("mine")) }
                #expect(error == PostgreSQL.Error(.decoding("mine")))
            }

            @Test func `a statement after one that ran out of time is refused at once`() async throws {
                var configuration = try database.configuration
                configuration.timeout.statement = .seconds(2)
                let impatient = try PostgreSQL.Database(configuration: configuration)
                let error = await #expect(throws: PostgreSQL.Error.self) {
                    try await impatient.read { connection throws(PostgreSQL.Error) in
                        do throws(ISO.`9075`.`3`.Error) {
                            _ = try connection.execute("SELECT pg_sleep(30)")
                        } catch {
                            #expect(connection.failure(of: error).kind == .timeout)
                        }
                        do throws(ISO.`9075`.`3`.Error) {
                            _ = try connection.execute("SELECT 1")
                        } catch {
                            throw connection.failure(of: error)
                        }
                    }
                }
                #expect(error?.kind == .closed)
                #expect(error?.statement == "SELECT 1")
                await impatient.close()
            }

            @Test(.bug("https://github.com/rule-codes/Issues/issues/431")) func `the server ends a transaction that sits idle past its limit`() async throws {
                var configuration = try database.configuration
                configuration.timeout.idle = .seconds(1)
                configuration.poolSize = 1
                let impatient = try PostgreSQL.Database(configuration: configuration)
                await #expect(throws: PostgreSQL.Error.self) {
                    try await impatient.write { connection throws(PostgreSQL.Error) in
                        do throws(ISO.`9075`.`3`.Error) {
                            _ = try connection.execute("SELECT 1")
                            Thread.sleep(forTimeInterval: 3)
                            _ = try connection.execute("SELECT 1")
                        } catch {
                            throw connection.failure(of: error)
                        }
                    }
                }
                _ = try await impatient.read { _ throws(PostgreSQL.Error) in }
                await impatient.close()
            }

            @Test func `a task that is already cancelled gets no connection`() async throws {
                let database = try database
                let asking = Task {
                    unsafe withUnsafeCurrentTask { unsafe $0?.cancel() }
                    try await database.read { _ throws(PostgreSQL.Error) in }
                }
                let error = await #expect(throws: PostgreSQL.Error.self) { try await asking.value }
                #expect(error?.kind == .cancelled)
            }

            @Test func `a database that is closed twice refuses the work after it`() async throws {
                let closing = try PostgreSQL.Database(configuration: database.configuration)
                await closing.close()
                await closing.close()
                let error = await #expect(throws: PostgreSQL.Error.self) { try await closing.read { _ throws(PostgreSQL.Error) in } }
                #expect(error?.kind == .closed)
            }

            @Test func `a lease that is given back twice gives its connection back once`() async throws {
                var configuration = try database.configuration
                configuration.poolSize = 1
                let single = try PostgreSQL.Database(configuration: configuration)
                var lease = try await single.engine.lease()
                let session = lease.session
                #expect(await single.engine.stop(lease.core()), "nothing is asked, so nothing needs a cancel request")
                await lease.release()
                await lease.release()
                var next = try await single.engine.lease()
                let (isSame, isIdle) = (next.session === session, next.idle)
                await next.release()
                #expect(isSame)
                #expect(isIdle)
                await single.close()
            }

            @Test func `a read on an idle connection that broke fails when the server takes no new one`() async throws {
                let proxy = try await PostgreSQL.Proxy(to: database.configuration)
                var configuration = proxy.configuration
                configuration.poolSize = 1
                let single = try PostgreSQL.Database(configuration: configuration)
                try await single.read { _ throws(PostgreSQL.Error) in }
                await proxy.close()
                await #expect(throws: PostgreSQL.Error.self) { try await single.read { _ throws(PostgreSQL.Error) in } }
                await single.close()
            }

            func single() throws -> PostgreSQL.Database {
                var configuration = try database.configuration
                configuration.poolSize = 1
                return try PostgreSQL.Database(configuration: configuration)
            }

            @Test func `a transaction whose connection breaks after its first answer is not run again`() async throws {
                let single = try single()
                try await single.read { _ throws(PostgreSQL.Error) in }
                let runs = Mutex(0)
                await #expect(throws: PostgreSQL.Error.self) {
                    try await single.write { connection throws(PostgreSQL.Error) in
                        runs.withLock { $0 += 1 }
                        do throws(ISO.`9075`.`3`.Error) {
                            _ = try connection.execute("SELECT pg_terminate_backend(pg_backend_pid())")
                            _ = try connection.execute("SELECT 1")
                        } catch {
                            throw connection.failure(of: error)
                        }
                    }
                }
                #expect(runs.withLock { $0 } == 1)
                var next = try await single.engine.lease()
                let isIdle = next.idle
                await next.release()
                #expect(!isIdle, "the broken connection does not go back to the pool")
                await single.close()
            }

            @Test func `a connection that breaks outside a transaction does not go back to the pool`() async throws {
                let single = try single()
                await #expect(throws: ISO.`9075`.`3`.Error.self) {
                    try await single.write(transaction: .omitted) { connection throws(ISO.`9075`.`3`.Error) in
                        _ = try connection.execute("SELECT pg_terminate_backend(pg_backend_pid())")
                        _ = try connection.execute("SELECT 1")
                    }
                }
                var next = try await single.engine.lease()
                let isIdle = next.idle
                await next.release()
                #expect(!isIdle)
                await single.close()
            }

            @Test func `a transaction gives its thread back for the next`() async throws {
                let single = try single()
                let worker = single.engine.workers.lease()
                single.engine.workers.release(worker)
                try await single.read { _ throws(PostgreSQL.Error) in }
                #expect(single.engine.workers.lease() === worker)
                await single.close()
            }

            @Test func `a lease of a broken connection closes it, and the next is a new one`() async throws {
                let single = try single()
                var lease = try await single.engine.lease()
                let session = lease.session
                session.breaks()
                await lease.release()
                #expect(session.slot.isEmpty)
                var next = try await single.engine.lease()
                let isIdle = next.idle
                await next.release()
                #expect(!isIdle)
                await single.close()
            }

            @Test func `a connection asks only while a statement runs, and none after it is given up`() async throws {
                let single = try single()
                var lease = try await single.engine.lease()
                let core = lease.core()
                try core.run("SELECT 1")
                #expect(!core.isAsking)
                #expect(core.hasAnswered)
                #expect(core.discard() == "the connection was closed")
                #expect(core.isAbandoned)
                #expect(core.session.isBroken)
                await lease.release()
                await single.close()
            }

            @Test func `a database that is dropped without being closed closes its idle connection`() async throws {
                try await single().read { _ throws(PostgreSQL.Error) in }
            }

            @Test func `a connection that listened is not lent again`() async throws {
                let single = try single()
                let channel = PostgreSQL.Notification.Channel(try PostgreSQL.Identifier("listened"))
                try await single.listen(on: channel) { _ throws(ISO.`9075`.`3`.Error) in }
                var lease = try await single.engine.lease()
                let isIdle = lease.idle
                #expect(!isIdle)
                await lease.release()
                await single.close()
            }

            @Test func `a pause that is cancelled says that its time did not pass`() async {
                let pausing = Task { await PostgreSQL.Database.Engine.pauses(for: .seconds(60)) }
                pausing.cancel()
                #expect(await pausing.value == false)
                #expect(await PostgreSQL.Database.Engine.pauses(for: .zero))
            }

            @Test func `a row has no value past its columns, nor before the first`() throws {
                let row = PostgreSQL.Row(fields: [], values: [nil])
                #expect(throws: ISO.`9075`.`3`.Error.decoding("no column 0")) { try row.value(at: 0) }
                #expect(throws: ISO.`9075`.`3`.Error.decoding("no column \(Ordinal(UInt.max))")) { try row.value(at: Ordinal(UInt.max)) }
            }

            @Test func `a value that is not of its column's type names the column`() throws {
                let row = PostgreSQL.Row(fields: [.init(name: "a", kind: .int4, size: 4, format: .binary)], values: [[]])
                let error = #expect(throws: ISO.`9075`.`3`.Error.self) { try row.value(at: 0) }
                #expect("\(String(describing: error))".contains("column 0 (a): "), "\(String(describing: error))")
            }

            @Test func `the tag of a statement gives its count of rows, where it has one`() {
                var outcome = PostgreSQL.Link.Outcome()
                #expect(outcome.count == nil)
                outcome.tag = "INSERT 0 3"
                #expect(outcome.count == 3)
                outcome.tag = "UPDATE -1"
                #expect(outcome.count == nil)
                outcome.tag = "CREATE TABLE"
                #expect(outcome.count == nil)
            }
        }
    }
#endif
