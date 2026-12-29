#if Socket && !os(Windows)
    internal import PostgreSQL
    internal import PostgreSQL_SQL
    internal import PostgreSQL_Scratch

    extension PostgreSQL.Test.Database {
        struct Copy {
            let administration: Administration
            let name: ISO.`9075`.`2`.Identifier
            let database: PostgreSQL.Database
            let held: Cardinal
            private let slots: PostgreSQL.Scratch.Slots

            init(
                of template: ISO.`9075`.`2`.Identifier,
                alone: Bool,
                slots: PostgreSQL.Scratch.Slots = PostgreSQL.Scratch.slots,
                on configuration: PostgreSQL.Configuration
            ) async throws(PostgreSQL.Error) {
                let held = alone ? slots.limit : .one
                do throws(Async.Semaphore.Error) {
                    try await slots.take(held)
                } catch {
                    throw PostgreSQL.Error(kind: .cancelled, message: "no slot for a test database: \(error)")
                }
                let name = PostgreSQL.Scratch.fresh()
                let administration: Administration
                do throws(PostgreSQL.Error) {
                    administration = try await Administration(configuration: configuration)
                } catch {
                    slots.give(held)
                    throw error
                }
                do throws(PostgreSQL.Error) {
                    try await administration.create(name, from: template)
                    self.database = try administration.opened(name, poolSize: 4)
                } catch {
                    await administration.discard(name)
                    slots.give(held)
                    throw error
                }
                self.administration = administration
                self.name = name
                self.held = held
                self.slots = slots
            }
        }
    }

    extension PostgreSQL.Test.Database.Copy {
        func release() async throws(PostgreSQL.Error) {
            defer { slots.give(held) }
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
            slots.give(held)
        }
    }
#endif
