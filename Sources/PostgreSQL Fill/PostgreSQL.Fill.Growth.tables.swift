#if Socket && os(Linux)
    import Cardinal
    public import ISO_9075_2
    import ISO_9075_3
    import JSON
    import Kernel_Memory_Allocation
    public import PostgreSQL
    public import PostgreSQL_SQL

    extension PostgreSQL.Fill.Growth {
        public func lines(
            on database: PostgreSQL.Database,
            unmeasured: [Unmeasured] = [],
            requests: () -> [Request],
            note: (String) -> Void = { print($0) }
        ) async throws(ISO.`9075`.`3`.Error) -> String {
            let small = try await measure(on: database, size: size, requests: requests, note: note)
            try await empty(database)
            let large = try await measure(on: database, size: size.add.saturating(size), requests: requests, note: note)

            var lines: [String] = []
            lines.reserveCapacity(small.count + unmeasured.count)
            for (name, first) in small.sorted(by: { $0.key < $1.key }) {
                switch (first, large[name]) {
                case (.counted(let first), .counted(let second)):
                    lines.append(line(growth: name, small: first, large: second))

                case (.refused(let reason), _), (_, .some(.refused(let reason))):
                    lines.append(line(unmeasured: .init(name: name, reason: reason)))

                case (_, nil):
                    lines.append(line(unmeasured: .init(name: name, reason: "not made with the larger store")))
                }
            }
            for request in unmeasured {
                lines.append(line(unmeasured: request))
            }
            return lines.joined(separator: "\n") + "\n"
        }

        private func line(growth name: String, small: Memory.Allocation.Count, large: Memory.Allocation.Count) -> String {
            JSON.object([
                ("target", .string(target)), ("growth", .string(name)), ("size", .number(Int(clamping: size))),
                ("small", .number(Int(clamping: small.calls))), ("large", .number(Int(clamping: large.calls))),
                ("small bytes", .number(Int(clamping: small.bytes))), ("large bytes", .number(Int(clamping: large.bytes))),
            ]).serialize()
        }

        private func line(unmeasured request: Unmeasured) -> String {
            JSON.object([("target", .string(target)), ("unmeasured", .string(request.name)), ("reason", .string(request.reason))]).serialize()
        }

        private func measure(
            on database: PostgreSQL.Database,
            size: Cardinal,
            requests: () -> [Request],
            note: (String) -> Void
        ) async throws(ISO.`9075`.`3`.Error) -> [String: Outcome] {
            let tables = try await Self.tables(of: database)
            let values = Dictionary(columns.map { ($0.name, $0.value) }) { _, last in last }
            let shared = tables.flatMap { table in
                table.columns.compactMap { column in
                    values[column.name].map { PostgreSQL.Fill.Pin(table: table.label, column: column.name, value: $0) }
                }
            }
            let report = try await PostgreSQL.Fill(size: size, pins: shared + pins).run(on: database)
            for gap in report.gaps { note("fill \(size): \(gap)") }

            var outcomes: [String: Outcome] = [:]
            for request in requests() {
                outcomes[request.name] = await counted(request, size: size, note: note)
            }
            return outcomes
        }

        private func counted(_ request: Request, size: Cardinal, note: (String) -> Void) async -> Outcome {
            _ = await request.make()
            do throws(Memory.Allocation.Count.Error) {
                let before = try Memory.Allocation.Count.capture()
                let answer = await request.make()
                let after = try Memory.Allocation.Count.capture()
                note("request \(size): \(request.name): answer of \(answer.bytes) bytes")
                if let refusal = answer.refusal { return .refused(refusal) }
                return .counted(after.since(before))
            } catch {
                return .refused("allocations are not counted: \(error)")
            }
        }

        private func empty(_ database: PostgreSQL.Database) async throws(ISO.`9075`.`3`.Error) {
            let names = try await Self.tables(of: database).map { table in
                "\(ISO.`9075`.`2`.Identifier(table.schema).delimited).\(ISO.`9075`.`2`.Identifier(table.name).delimited)"
            }
            guard !names.isEmpty else { return }
            let list = names.joined(separator: ", ")
            try await database.write { (connection: borrowing PostgreSQL.Connection) throws(ISO.`9075`.`3`.Error) in
                _ = try connection.execute("TRUNCATE \(raw: list) RESTART IDENTITY CASCADE")
            }
        }

        private static func tables(of database: PostgreSQL.Database) async throws(ISO.`9075`.`3`.Error) -> [PostgreSQL.Fill.Table] {
            try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                try PostgreSQL.Fill.Catalogue.tables(on: connection)
            }.values.sorted { $0.label < $1.label }
        }
    }
#endif
