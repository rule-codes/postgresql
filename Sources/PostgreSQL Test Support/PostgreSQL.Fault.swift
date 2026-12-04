#if PostgresNIO && !os(Windows)
    public import PostgreSQL
    internal import ISO_9075_Call_Level_Interface
    internal import ISO_9075_Foundation
    internal import Cardinal
    public import Testing

    extension PostgreSQL {
        /// A way the path to the database fails without telling the client: what ``Fault/Proxy`` puts between a
        /// database and its server, and what ``Fault/check(configuration:open:request:close:sourceLocation:)`` runs a store through.
        ///
        /// In each, the connections already open go silent: they stay open, and nothing they send arrives, in either
        /// direction. The faults differ in what a new connection meets.
        public enum Fault: String, Sendable, CaseIterable {
            /// The server's process stops: a new connection is accepted and is never answered.
            case frozen

            /// The server is taken off the network: a new connection is refused at once.
            case offline

            /// Something between the client and the server stops forwarding the connections it holds and keeps them
            /// open: a new connection works.
            case silentDrop
        }
    }

    extension PostgreSQL.Fault: CustomStringConvertible {
        public var description: String { rawValue }
    }

    extension PostgreSQL.Fault {
        /// Puts this fault between a store and the server `configuration` names, and records an issue for every way the
        /// store does not get through it.
        ///
        /// The store is opened by `open` over a database made from the configuration it is given: the one passed,
        /// pointed at a ``Proxy``, with a pool of three connections and limits of two seconds on opening a connection,
        /// on waiting for one, and on each statement. `request` is one request of the store that reads the database.
        ///
        /// After a few requests that open the pool's connections, the fault is put. Then every request has to end, with
        /// an answer or an error, within the sum of those limits and a margin. Through ``silentDrop`` a request has to
        /// succeed again over a new connection within as many requests as the pool held connections, and one more.
        /// Through ``frozen`` and ``offline`` requests fail; once the fault is healed, a request has to succeed again
        /// within the same count.
        public func check<Store: Sendable>(
            configuration: PostgreSQL.Configuration,
            open: @Sendable (PostgreSQL.Configuration) async throws -> Store,
            request: @escaping @Sendable (Store) async throws -> Void,
            close: @Sendable (Store) async -> Void,
            sourceLocation: SourceLocation = #_sourceLocation
        ) async throws {
            let proxy = try await Proxy(to: configuration)
            var limited = proxy.configuration
            limited.poolSize = 3
            limited.timeout = .init(connect: .seconds(2), acquire: .seconds(2), statement: .seconds(2))
            let bound = limited.timeout.connect + limited.timeout.acquire + limited.timeout.statement + .seconds(3)
            let store = try await open(limited)

            await withTaskGroup { group in
                for _ in 0..<Int(clamping: limited.poolSize) {
                    group.addTask {
                        do { try await request(store) } catch {}
                    }
                }
            }
            if case let outcome = await Self.attempt(within: bound, { try await request(store) }), !outcome.succeeded {
                Issue.record("before the fault, a request did not succeed: \(outcome)", sourceLocation: sourceLocation)
            }
            let opened = proxy.forwarded
            let tries = opened + 1

            proxy.put(self)
            switch self {
            case .silentDrop:
                await recovers(within: tries, bound: bound, request: { try await request(store) }, sourceLocation: sourceLocation)
                #expect(proxy.forwarded > opened, "the pool opened no new connection", sourceLocation: sourceLocation)

            case .frozen, .offline:
                for _ in 0..<2 {
                    let outcome = await Self.attempt(within: bound) { try await request(store) }
                    switch outcome {
                    case .hung:
                        Issue.record("\(self): a request had no answer in \(bound)", sourceLocation: sourceLocation)

                    case .succeeded:
                        Issue.record("\(self): a request succeeded with the server out of reach", sourceLocation: sourceLocation)

                    case .failed:
                        break
                    }
                }
                proxy.heal()
                await recovers(within: tries, bound: bound, request: { try await request(store) }, sourceLocation: sourceLocation)
            }

            await proxy.close()
            await close(store)
        }

        /// The same check for a ``PostgreSQL/Database`` itself, whose request is a read of `SELECT 1`.
        public func check(
            configuration: PostgreSQL.Configuration,
            sourceLocation: SourceLocation = #_sourceLocation
        ) async throws {
            try await check(
                configuration: configuration,
                open: { configuration in try PostgreSQL.Database(configuration: configuration) },
                request: { database in
                    _ = try await database.read { connection in try connection.execute("SELECT 1") }
                },
                close: { database in await database.close() },
                sourceLocation: sourceLocation
            )
        }

        private func recovers(
            within tries: Int,
            bound: Duration,
            request: @escaping @Sendable () async throws -> Void,
            sourceLocation: SourceLocation
        ) async {
            var outcomes: [Outcome] = []
            for _ in 0..<tries {
                let outcome = await Self.attempt(within: bound, request)
                outcomes.append(outcome)
                if outcome.succeeded { return }
                if case .hung = outcome {
                    Issue.record("\(self): a request had no answer in \(bound)", sourceLocation: sourceLocation)
                    return
                }
            }
            Issue.record("\(self): no request succeeded in \(tries) tries: \(outcomes)", sourceLocation: sourceLocation)
        }
    }

    extension PostgreSQL.Fault {
        /// Runs `request` and waits for it at most `bound`. A request that has not ended by then is left running: what
        /// it waits for may never come.
        static func attempt(within bound: Duration, _ request: @escaping @Sendable () async throws -> Void) async -> Outcome {
            let once = Once()
            return await withCheckedContinuation { continuation in
                once.set(continuation)
                Task {
                    do {
                        try await request()
                        once.resume(.succeeded)
                    } catch {
                        once.resume(.failed("\(error)"))
                    }
                }
                Task {
                    do { try await ContinuousClock().sleep(for: bound) } catch { return }
                    once.resume(.hung)
                }
            }
        }
    }
#endif
