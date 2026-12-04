public import ISO_9075_Foundation
public import SQL

extension PostgreSQL.Window {
    public struct Specification {
        let partitions: [ISO.`9075`.Fragment]
        let orderings: [ISO.`9075`.Fragment]
        let frame: PostgreSQL.Window.Frame?

        public init() {
            self.init(partitions: [], orderings: [], frame: nil)
        }

        init(partitions: [ISO.`9075`.Fragment], orderings: [ISO.`9075`.Fragment], frame: PostgreSQL.Window.Frame?) {
            self.partitions = partitions
            self.orderings = orderings
            self.frame = frame
        }
    }
}

extension PostgreSQL.Window.Specification: Sendable {}

extension PostgreSQL.Window.Specification {
    var queryFragment: ISO.`9075`.Fragment {
        ([
            partitions.isEmpty ? nil : "PARTITION BY \(partitions.joined(separator: ", "))",
            orderings.isEmpty ? nil : "ORDER BY \(orderings.joined(separator: ", "))",
            frame?.queryFragment,
        ] as [ISO.`9075`.Fragment?])
        .compactMap(\.self)
        .joined(separator: " ")
    }
}

extension PostgreSQL.Window.Specification {
    public func partition(by expression: some SQL.QueryExpression) -> Self {
        Self(partitions: partitions + [expression.queryFragment], orderings: orderings, frame: frame)
    }

    public func partition(
        @SQL.QueryFragmentBuilder<()>
        by expressions: () -> [ISO.`9075`.Fragment]
    ) -> Self {
        Self(partitions: partitions + expressions(), orderings: orderings, frame: frame)
    }

    public func order(by expression: some SQL.QueryExpression) -> Self {
        Self(partitions: partitions, orderings: orderings + [expression.queryFragment], frame: frame)
    }

    public func order(
        @SQL.QueryFragmentBuilder<()>
        by expressions: () -> [ISO.`9075`.Fragment]
    ) -> Self {
        Self(partitions: partitions, orderings: orderings + expressions(), frame: frame)
    }

    public func framed(_ frame: PostgreSQL.Window.Frame) -> Self {
        Self(partitions: partitions, orderings: orderings, frame: frame)
    }

    public func rows(
        between start: PostgreSQL.Window.Bound,
        and end: PostgreSQL.Window.Bound,
        excluding exclusion: PostgreSQL.Window.Exclusion? = nil
    ) -> Self {
        framed(PostgreSQL.Window.Frame(.rows, from: start, to: end, excluding: exclusion))
    }

    public func rows(
        _ start: PostgreSQL.Window.Bound,
        excluding exclusion: PostgreSQL.Window.Exclusion? = nil
    ) -> Self {
        framed(PostgreSQL.Window.Frame(.rows, from: start, excluding: exclusion))
    }

    public func range(
        between start: PostgreSQL.Window.Bound,
        and end: PostgreSQL.Window.Bound,
        excluding exclusion: PostgreSQL.Window.Exclusion? = nil
    ) -> Self {
        framed(PostgreSQL.Window.Frame(.range, from: start, to: end, excluding: exclusion))
    }

    public func range(
        _ start: PostgreSQL.Window.Bound,
        excluding exclusion: PostgreSQL.Window.Exclusion? = nil
    ) -> Self {
        framed(PostgreSQL.Window.Frame(.range, from: start, excluding: exclusion))
    }

    public func groups(
        between start: PostgreSQL.Window.Bound,
        and end: PostgreSQL.Window.Bound,
        excluding exclusion: PostgreSQL.Window.Exclusion? = nil
    ) -> Self {
        framed(PostgreSQL.Window.Frame(.groups, from: start, to: end, excluding: exclusion))
    }

    public func groups(
        _ start: PostgreSQL.Window.Bound,
        excluding exclusion: PostgreSQL.Window.Exclusion? = nil
    ) -> Self {
        framed(PostgreSQL.Window.Frame(.groups, from: start, excluding: exclusion))
    }
}
