#if PostgresNIO && !os(Windows)
    internal import PostgreSQL
    internal import ISO_9075_Call_Level_Interface

    extension PostgreSQL.Test.Database {
        /// One test case's copy of the template, open, holding one of the process's slots until it is released or
        /// discarded.
        struct Copy {
            let administration: Administration
            let name: ISO.`9075`.Identifier
            let database: PostgreSQL.Database

            /// Takes a slot, waiting for one when none is free, and copies `template` on `configuration`'s server.
            init(of template: ISO.`9075`.Identifier, on configuration: PostgreSQL.Configuration) async throws(PostgreSQL.Error) {
                await PostgreSQL.Test.Database.slots.wait()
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
        /// Closes and drops the copy, and gives its slot back.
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

        /// Closes the copy and drops it if it can, after a failure that matters more than one of the drop's.
        func discard() async {
            await database.close()
            await administration.discard(name)
            PostgreSQL.Test.Database.slots.signal()
        }
    }
#endif
