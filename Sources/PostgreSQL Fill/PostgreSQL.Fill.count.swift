#if Socket && !os(Windows)
    import Cardinal
    public import ISO_9075_2
    import ISO_9075_3
    public import PostgreSQL
    public import PostgreSQL_SQL

    extension PostgreSQL.Fill {
        public func run(on database: PostgreSQL.Database) async throws(ISO.`9075`.`3`.Error) -> Report {
            let tables = try await database.read { connection throws(ISO.`9075`.`3`.Error) in
                try Catalogue.tables(on: connection)
            }
            let plan = Plan(tables: tables, pins: pins)
            let order = plan.order
            var report = Report()
            let last = Int(clamping: size) - 1
            var done: Set<String> = []
            var later: [(id: String, reference: Reference)] = []
            let known = Set(
                tables.values.flatMap { table in
                    table.columns.flatMap { ["\(table.name).\($0.name)", "\(table.label).\($0.name)"] }
                }
            )
            for pin in pins where !known.contains("\(pin.table).\(pin.column)") {
                report.gaps.append(Gap(table: pin.table, column: pin.column, reason: "a pin names no such column"))
            }
            for (position, id) in order.enumerated() {
                guard let table = tables[id] else { continue }
                var omitted: Set<String> = []
                var failure: String?
                for reference in table.references where reference.parent != id && !done.contains(reference.parent) {
                    let parent = tables[reference.parent]?.label ?? "a table outside the searched schemas"
                    if !plan.optional(reference, of: id) {
                        if tables[reference.parent] != nil { failure = "its parent \(parent) has no rows" }
                    } else {
                        omitted.formUnion(reference.columns)
                        if order.dropFirst(position + 1).contains(reference.parent) {
                            later.append((id: id, reference: reference))
                        } else {
                            report.gaps += reference.columns.map {
                                Gap(table: table.label, column: $0, reason: "left null: its parent \(parent) has no rows")
                            }
                        }
                    }
                }
                let own = Set(table.references.filter { $0.parent == id }.flatMap(\.columns))
                var names: [ISO.`9075`.`2`.Fragment] = []
                var values: [ISO.`9075`.`2`.Fragment] = []
                for column in table.columns where !column.generated && !omitted.contains(column.name) && failure == nil {
                    if let value = plan.value(of: column.name, in: id, row: "g.i") {
                        names.append("\(quote: column.name)")
                        let roots = own.contains(column.name)
                        values.append(roots && !column.required ? "CASE WHEN g.i = 0 THEN NULL ELSE \(value) END" : value)
                    } else if column.defaulted || !column.identity.isEmpty {
                        report.gaps.append(Gap(table: table.label, column: column.name, reason: "left to its default: no value for the type \(column.declared)"))
                    } else if !column.required {
                        report.gaps.append(Gap(table: table.label, column: column.name, reason: "left null: no value for the type \(column.declared)"))
                    } else {
                        failure = "no value for the type \(column.declared) of its column \(column.name)"
                    }
                }
                if let failure {
                    report.gaps.append(Gap(table: table.label, reason: failure))
                    continue
                }
                let target: ISO.`9075`.`2`.Fragment = "\(quote: table.schema).\(quote: table.name)"
                let overriding: ISO.`9075`.`2`.Fragment = table.columns.contains { $0.identity == "a" } ? "OVERRIDING SYSTEM VALUE " : ""
                let insert: ISO.`9075`.`2`.Fragment = """
                    INSERT INTO \(target) (\(names.joined(separator: ", "))) \(overriding)\
                    SELECT \(values.joined(separator: ", ")) FROM generate_series(0, \(raw: last)) AS g(i) ON CONFLICT DO NOTHING
                    """
                do throws(ISO.`9075`.`3`.Error) {
                    let rows = try await database.write { (connection: borrowing PostgreSQL.Connection) throws(ISO.`9075`.`3`.Error) -> Cardinal in
                        _ = try connection.execute(insert)
                        return try Self.count(of: target, on: connection)
                    }
                    report.rows[table.label] = rows
                    if rows > Cardinal.zero { done.insert(id) }
                    if rows < size {
                        report.gaps.append(Gap(table: table.label, reason: "holds \(rows) of \(size) rows: its unique constraints refuse the others"))
                    }
                } catch {
                    report.gaps.append(Gap(table: table.label, reason: "\(error)"))
                }
            }
            for (id, reference) in later {
                await link(reference, of: id, plan: plan, last: last, filled: done, on: database, into: &report)
            }
            for id in order where done.contains(id) {
                guard let table = tables[id] else { continue }
                await settle(table, on: database, into: &report)
            }
            return report
        }

        private static func count(
            of target: ISO.`9075`.`2`.Fragment,
            on connection: borrowing PostgreSQL.Connection
        ) throws(ISO.`9075`.`3`.Error) -> Cardinal {
            let counts = try connection.fetchAll("SELECT CAST(count(*) AS TEXT) FROM \(target)") { row throws(ISO.`9075`.`3`.Error) -> Cardinal in
                guard case .text(let text) = try row.value(at: 0), let count = UInt(text) else { throw .decoding("a count") }
                return Cardinal(count)
            }
            return counts.first ?? Cardinal.zero
        }

        private func link(
            _ reference: Reference,
            of id: String,
            plan: Plan,
            last: Int,
            filled: Set<String>,
            on database: PostgreSQL.Database,
            into report: inout Report
        ) async {
            guard let table = plan.tables[id] else { return }
            let gaps = { (reason: String) in reference.columns.map { Gap(table: table.label, column: $0, reason: "left null: \(reason)") } }
            guard filled.contains(id), filled.contains(reference.parent) else {
                report.gaps += gaps("a table of its cycle of foreign keys has no rows")
                return
            }
            let key = table.keys.first { Set($0).isDisjoint(with: reference.columns) } ?? []
            let sets = reference.columns.compactMap { column -> ISO.`9075`.`2`.Fragment? in
                plan.value(of: column, in: id, row: "g.i").map { "\(quote: column) = \($0)" }
            }
            let matches = key.compactMap { column -> ISO.`9075`.`2`.Fragment? in
                plan.value(of: column, in: id, row: "g.i").map { "t.\(quote: column) = \($0)" }
            }
            guard !key.isEmpty, sets.count == reference.columns.count, matches.count == key.count else {
                report.gaps += gaps("on a cycle of foreign keys, and no unique key finds the table's rows")
                return
            }
            let update: ISO.`9075`.`2`.Fragment = """
                UPDATE \(quote: table.schema).\(quote: table.name) AS t SET \(sets.joined(separator: ", ")) \
                FROM generate_series(0, \(raw: last)) AS g(i) WHERE \(matches.joined(separator: " AND "))
                """
            do throws(ISO.`9075`.`3`.Error) {
                try await database.write { (connection: borrowing PostgreSQL.Connection) throws(ISO.`9075`.`3`.Error) in
                    _ = try connection.execute(update)
                }
            } catch {
                report.gaps += gaps("\(error)")
            }
        }

        private func settle(_ table: Table, on database: PostgreSQL.Database, into report: inout Report) async {
            let target: ISO.`9075`.`2`.Fragment = "\(quote: table.schema).\(quote: table.name)"
            let written = "\(ISO.`9075`.`2`.Identifier(table.schema).delimited).\(ISO.`9075`.`2`.Identifier(table.name).delimited)"
            let numbers = table.columns.filter { ["int2", "int4", "int8"].contains($0.base) && ($0.defaulted || !$0.identity.isEmpty) }
            let moves = numbers.map { column -> ISO.`9075`.`2`.Fragment in
                """
                SELECT CAST(setval(s.name, m.top) AS TEXT)
                FROM (SELECT pg_get_serial_sequence(\(text: written), \(text: column.name)) AS name) AS s,
                    (SELECT max(\(quote: column.name)) AS top FROM \(target)) AS m
                WHERE s.name IS NOT NULL AND m.top IS NOT NULL
                """
            }
            do throws(ISO.`9075`.`3`.Error) {
                try await database.write { (connection: borrowing PostgreSQL.Connection) throws(ISO.`9075`.`3`.Error) in
                    for move in moves {
                        _ = try connection.execute(move)
                    }
                    _ = try connection.execute("ANALYZE \(target)")
                }
            } catch {
                report.gaps.append(Gap(table: table.label, reason: "filled, but its sequences were not moved: \(error)"))
            }
        }
    }
#endif
