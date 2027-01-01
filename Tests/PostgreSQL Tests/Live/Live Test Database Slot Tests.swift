#if Socket && !os(Windows)
    import PostgreSQL_SQL
    import PostgreSQL_Scratch
    import Standard_Library_Extensions_Test_Support
    import Testing

    extension `Live Tests` {
        @Suite(.hang) struct `Test database slots` {
            @Test func `a taker of more slots than there are that is cancelled gives back the ones it had, and its turn`() async throws {
                let slots = PostgreSQL.Scratch.Slots(limit: 1)
                let taking = Task { try await slots.take(2) }
                taking.cancel()
                await #expect(throws: Async.Semaphore.Error.cancelled) { try await taking.value }
                try await slots.take(1)
                await #expect(throws: Async.Semaphore.Error.timeout) { try await slots.permits.wait(timeout: .milliseconds(10)) }
            }

            @Test func `two takers of every slot take them one after the other, not half each`() async throws {
                let slots = PostgreSQL.Scratch.Slots(limit: 2)
                try await slots.take(2)
                try await withThrowingTaskGroup { group in
                    for _ in 0..<2 {
                        group.addImmediateTask {
                            try await slots.take(2)
                            slots.give(2)
                        }
                    }
                    #expect(slots.permits.metrics.waiters == 1)
                    slots.give(2)
                    try await group.waitForAll()
                }
            }
        }
    }
#endif
