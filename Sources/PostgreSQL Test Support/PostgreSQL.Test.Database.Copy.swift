#if (PostgresNIO || Socket) && !os(Windows)
    internal import PostgreSQL
    internal import ISO_9075_Call_Level_Interface
    internal import Async_Semaphore

    extension PostgreSQL.Test.Database {
        struct Copy {
            let administration: Administration
            let name: ISO.`9075`.Identifier
            let database: PostgreSQL.Database

            init(of template: ISO.`9075`.Identifier, on configuration: PostgreSQL.Configuration) async throws(PostgreSQL.Error) {
                do throws(Async.Semaphore.Error) {
                    try await PostgreSQL.Test.Database.slots.wait()
                } catch {
                    throw PostgreSQL.Error(slot: error)
                }
                let name = PostgreSQL.Scratch.fresh()
                let administration: Administration
                do throws(PostgreSQL.Error) {
                    administration = try await Administration(configuration: configuration)
                } catch {
                    PostgreSQL.Test.Database.slots.signal()
                    throw error
                }
                do throws(PostgreSQL.Error) {
                    try await administration.create(name, from: template)
                    self.database = try administration.opened(name, poolSize: 4)
                } catch {
                    await administration.discard(name)
                    PostgreSQL.Test.Database.slots.signal()
                    throw error
                }
                self.administration = administration
                self.name = name
            }
        }
    }

    extension PostgreSQL.Test.Database.Copy {
        func release() async throws(PostgreSQL.Error) {
            defer { PostgreSQL.Test.Database.slots.signal() }
            await database.close()
            do throws(PostgreSQL.Error) {
                try await administration.drop(name)
            } catch {
                await administration.close()
                throw error
            }
            await administration.close()
        }

        func discard() async {
            await database.close()
            await administration.discard(name)
            PostgreSQL.Test.Database.slots.signal()
        }
    }

    extension PostgreSQL.Error {
        fileprivate init(slot error: Async.Semaphore.Error) {
            switch error {
            case .cancelled: self.init(kind: .cancelled, message: "the task was cancelled while it waited for a test database slot")
            case .timeout: self.init(kind: .timeout, message: "no test database slot came free in time")
            case .shutdown: self.init(kind: .closed, message: "the test database slots were shut down")
            }
        }
    }
#endif
