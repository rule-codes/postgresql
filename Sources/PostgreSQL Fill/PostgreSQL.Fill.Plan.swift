#if Socket && !os(Windows)
    import ISO_9075_2
    import PostgreSQL
    import PostgreSQL_SQL

    extension PostgreSQL.Fill {
        struct Plan: Sendable {
            var tables: [String: Table]
            var pins: [String: Pin]

            init(tables: [String: Table], pins: [Pin]) {
                self.tables = tables
                self.pins = Dictionary(pins.map { ("\($0.table).\($0.column)", $0) }) { _, last in last }
            }
        }
    }

    extension PostgreSQL.Fill.Plan {
        var order: [(id: String, table: PostgreSQL.Fill.Table)] {
            var seen: Set<String> = []
            var order: [(id: String, table: PostgreSQL.Fill.Table)] = []
            order.reserveCapacity(tables.count)
            for (id, _) in tables.sorted(by: { $0.value.label < $1.value.label }) {
                place(id, seen: &seen, order: &order)
            }
            return order
        }

        private func place(_ id: String, seen: inout Set<String>, order: inout [(id: String, table: PostgreSQL.Fill.Table)]) {
            guard let table = tables[id], seen.insert(id).inserted else { return }
            for reference in table.references {
                if optional(reference, of: id), needs(reference.parent, id) { continue }
                place(reference.parent, seen: &seen, order: &order)
            }
            order.append((id: id, table: table))
        }

        private func needs(_ id: String, _ other: String) -> Bool {
            var seen: Set<String> = []
            var next = [id]
            while let current = next.popLast() {
                for reference in tables[current]?.references ?? [] where !optional(reference, of: current) {
                    if reference.parent == other { return true }
                    if seen.insert(reference.parent).inserted { next.append(reference.parent) }
                }
            }
            return false
        }

        func optional(_ reference: PostgreSQL.Fill.Reference, of id: String) -> Bool {
            reference.columns.allSatisfy { tables[id]?.column(named: $0)?.required == false }
        }

        func pin(of column: String, in table: PostgreSQL.Fill.Table) -> PostgreSQL.Fill.Pin? {
            pins["\(table.label).\(column)"] ?? pins["\(table.name).\(column)"]
        }

        func distinct(in table: PostgreSQL.Fill.Table) -> Set<Int> {
            var distinct: Set<Int> = []
            var constant = Set(table.columns.map(\.name).filter { pin(of: $0, in: table) != nil })
            for reference in table.references {
                constant.formUnion(reference.columns)
            }
            var last: [String: (position: Int, columns: [String])] = [:]
            for (position, reference) in table.references.enumerated() {
                for column in reference.columns { last[column] = (position, reference.columns) }
            }
            for key in table.keys where Set(key).isSubset(of: constant) {
                guard let latest = key.lazy.compactMap({ last[$0] }).max(by: { $0.position < $1.position }) else { continue }
                distinct.insert(latest.position)
                constant.subtract(latest.columns)
            }
            return distinct
        }

        func value(
            of column: String,
            in id: String,
            row: ISO.`9075`.`2`.Fragment,
            visited: Set<String> = []
        ) -> ISO.`9075`.`2`.Fragment? {
            guard let table = tables[id], let found = table.column(named: column) else { return nil }
            var plain: ISO.`9075`.`2`.Fragment?
            let link = table.references.enumerated().lazy.compactMap { position, reference in
                reference.target(of: column).map { (position: position, parent: reference.parent, target: $0) }
            }.first
            if let link, !visited.contains("\(id).\(column)") {
                let parent: ISO.`9075`.`2`.Fragment =
                    switch (distinct(in: table).contains(link.position), link.parent == id) {
                    case (true, true): "GREATEST((\(row)) - 1, 0)"
                    case (true, false): row
                    case (false, _): "0"
                    }
                plain = value(of: link.target, in: link.parent, row: parent, visited: visited.union(["\(id).\(column)"]))
            } else {
                plain = found.value(of: row)
            }
            guard let pin = pin(of: column, in: table) else { return plain }
            let pinned: ISO.`9075`.`2`.Fragment = "CAST(\(text: pin.value) AS \(raw: found.declared))"
            guard table.keys.contains([column]), let plain else { return pinned }
            return "CASE WHEN (\(row)) = 0 THEN \(pinned) ELSE \(plain) END"
        }
    }
#endif
