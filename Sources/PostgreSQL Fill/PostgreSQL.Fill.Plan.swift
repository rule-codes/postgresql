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
        var order: [String] {
            var seen: Set<String> = []
            var order: [String] = []
            order.reserveCapacity(tables.count)
            for id in tables.keys.sorted(by: { (tables[$0]?.label ?? $0) < (tables[$1]?.label ?? $1) }) {
                place(id, seen: &seen, order: &order)
            }
            return order
        }

        private func place(_ id: String, seen: inout Set<String>, order: inout [String]) {
            guard let table = tables[id], seen.insert(id).inserted else { return }
            for reference in table.references {
                if optional(reference, of: id), needs(reference.parent, id) { continue }
                place(reference.parent, seen: &seen, order: &order)
            }
            order.append(id)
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
            var last: [String: Int] = [:]
            for (position, reference) in table.references.enumerated() {
                for column in reference.columns { last[column] = position }
            }
            for key in table.keys where Set(key).isSubset(of: constant) {
                guard let position = key.lazy.compactMap({ last[$0] }).max() else { continue }
                distinct.insert(position)
                constant.subtract(table.references[position].columns)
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
            let position = table.references.firstIndex { $0.columns.contains(column) }
            if let position, !visited.contains("\(id).\(column)") {
                let reference = table.references[position]
                guard let index = reference.columns.firstIndex(of: column) else { return nil }
                let parent: ISO.`9075`.`2`.Fragment =
                    switch (distinct(in: table).contains(position), reference.parent == id) {
                    case (true, true): "GREATEST((\(row)) - 1, 0)"
                    case (true, false): row
                    case (false, _): "0"
                    }
                plain = value(of: reference.targets[index], in: reference.parent, row: parent, visited: visited.union(["\(id).\(column)"]))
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
