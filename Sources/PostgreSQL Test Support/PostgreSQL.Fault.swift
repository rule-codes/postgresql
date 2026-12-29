#if Socket && !os(Windows)
    public import PostgreSQL
    public import PostgreSQL_SQL
    internal import PostgreSQL_Proxy
    public import Testing

    extension PostgreSQL {
        public enum Fault: String, Sendable, CaseIterable {
            case frozen

            case offline

            case silentDrop
        }
    }

    extension PostgreSQL.Fault {
        var reception: PostgreSQL.Proxy.Reception {
            switch self {
            case .frozen: .unanswered
            case .offline: .refused
            case .silentDrop: .forwarded
            }
        }
    }

    extension PostgreSQL.Fault: CustomStringConvertible {
        public var description: String { rawValue }
    }

    extension PostgreSQL.Fault {
        public func check<Store: Sendable, Opening: Swift.Error, Failure: Swift.Error>(
            configuration: PostgreSQL.Configuration,
            open: @Sendable (PostgreSQL.Configuration) async throws(Opening) -> Store,
            request: @escaping @Sendable (Store) async throws(Failure) -> Void,
            close: @Sendable (Store) async -> Void,
            sourceLocation: SourceLocation = #_sourceLocation
        ) async {
            await check(configuration: configuration, open: open, request: request, close: close, within: .seconds(15), sourceLocation: sourceLocation)
        }

        func check<Store: Sendable, Opening: Swift.Error, Failure: Swift.Error>(
            configuration: PostgreSQL.Configuration,
            open: @Sendable (PostgreSQL.Configuration) async throws(Opening) -> Store,
            request: @escaping @Sendable (Store) async throws(Failure) -> Void,
            close: @Sendable (Store) async -> Void,
            within bound: Duration,
            sourceLocation: SourceLocation = #_sourceLocation
        ) async {
            let proxy: PostgreSQL.Proxy
            do throws(PostgreSQL.Error) {
                proxy = try await PostgreSQL.Proxy(to: configuration)
            } catch {
                PostgreSQL.Test.record("the proxy did not start: \(error)", at: sourceLocation)
                return
            }
            var limited = proxy.configuration
            limited.poolSize = 3
            limited.timeout = .init(connect: .seconds(8), acquire: .seconds(2), statement: .seconds(2))
            let store: Store
            do throws(Opening) {
                store = try await open(limited)
            } catch {
                PostgreSQL.Test.record("the store did not open: \(error)", at: sourceLocation)
                await proxy.close()
                return
            }

            await withTaskGroup { group in
                for _ in 0..<Int(clamping: limited.poolSize) {
                    group.addTask {
                        _ = await Self.attempt(within: bound) { () throws(Failure) in try await request(store) }
                    }
                }
            }
            if case let outcome = await Self.attempt(within: bound, { () throws(Failure) in try await request(store) }), !outcome.succeeded {
                PostgreSQL.Test.record("before the fault, a request did not succeed: \(outcome)", at: sourceLocation)
            }
            let opened = proxy.forwarded

            proxy.silence(then: reception)
            switch self {
            case .silentDrop:
                await recovers(after: opened, bound: bound, request: { () throws(Failure) in try await request(store) }, sourceLocation: sourceLocation)
                #expect(proxy.forwarded > opened, "the pool opened no new connection", sourceLocation: sourceLocation)

            case .frozen, .offline:
                for _ in 0..<2 {
                    let outcome = await Self.attempt(within: bound) { () throws(Failure) in try await request(store) }
                    switch outcome {
                    case .hung:
                        PostgreSQL.Test.record("\(self): a request had no answer in \(bound)", at: sourceLocation)

                    case .succeeded:
                        PostgreSQL.Test.record("\(self): a request succeeded with the server out of reach", at: sourceLocation)

                    case .failed:
                        break
                    }
                }
                proxy.heal()
                await recovers(after: opened, bound: bound, request: { () throws(Failure) in try await request(store) }, sourceLocation: sourceLocation)
            }

            await proxy.close()
            await close(store)
        }

        public func check(
            configuration: PostgreSQL.Configuration,
            sourceLocation: SourceLocation = #_sourceLocation
        ) async {
            await check(
                configuration: configuration,
                open: { configuration throws(PostgreSQL.Error) in try PostgreSQL.Database(configuration: configuration) },
                request: { database throws(ISO.`9075`.`3`.Error) in
                    let _: Cardinal = try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                        try connection.execute("SELECT 1")
                    }
                },
                close: { database in await database.close() },
                sourceLocation: sourceLocation
            )
        }

        private func recovers<Failure: Swift.Error>(
            after lost: Int,
            bound: Duration,
            request: @escaping @Sendable () async throws(Failure) -> Void,
            sourceLocation: SourceLocation
        ) async {
            var outcomes: [Outcome] = []
            while outcomes.count <= lost {
                let outcome = await Self.attempt(within: bound, request)
                outcomes.append(outcome)
                if outcome.succeeded { return }
                if case .hung = outcome {
                    PostgreSQL.Test.record("\(self): a request had no answer in \(bound)", at: sourceLocation)
                    return
                }
            }
            PostgreSQL.Test.record("\(self): no request succeeded in \(outcomes.count) tries: \(outcomes)", at: sourceLocation)
        }
    }

    extension PostgreSQL.Fault {
        static func attempt<Failure: Swift.Error>(
            within bound: Duration,
            _ request: @escaping @Sendable () async throws(Failure) -> Void
        ) async -> Outcome {
            let (outcomes, first) = AsyncStream.makeStream(of: Outcome.self)
            Task {
                do throws(Failure) {
                    try await request()
                    first.yield(.succeeded)
                } catch {
                    first.yield(.failed("\(error)"))
                }
            }
            let limit = Task {
                do { try await ContinuousClock().sleep(for: bound) } catch { return }
                first.yield(.hung)
            }
            defer { limit.cancel() }
            for await outcome in outcomes { return outcome }
            return .hung
        }
    }
#endif
