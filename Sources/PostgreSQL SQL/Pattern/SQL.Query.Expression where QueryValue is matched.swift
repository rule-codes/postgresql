public import Cardinal
internal import ISO_9075_Foundation
public import SQL

extension SQL.Query.Expression where QueryValue == String {
    public func ilike(
        _ pattern: some StringProtocol,
        escape: Character? = nil
    ) -> some SQL.Query.Expression<Bool> {
        matching("ILIKE", pattern, escape: escape)
    }

    /// `SIMILAR TO`; negate it with `!`.
    public func similar(
        to pattern: some StringProtocol,
        escape: Character? = nil
    ) -> some SQL.Query.Expression<Bool> {
        matching("SIMILAR TO", pattern, escape: escape)
    }

    /// The POSIX regular expression match `~`, or `~*` when insensitive; negate it with `!`.
    public func matches(
        _ pattern: some StringProtocol,
        _ sensitivity: PostgreSQL.Pattern.Sensitivity = .sensitive
    ) -> some SQL.Query.Expression<Bool> {
        matching(sensitivity.operator, pattern)
    }

    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's regexp_like.
    public func regexpLike(
        _ pattern: some StringProtocol,
        flags: String? = nil
    ) -> some SQL.Query.Expression<Bool> {
        SQL.Expression(
            regexp("regexp_like", [String(pattern).queryFragment], [flags?.queryFragment], defaults: [""]),
            as: Bool.self
        )
    }

    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's regexp_count.
    public func regexpCount(
        _ pattern: some StringProtocol,
        start: Cardinal? = nil,
        flags: String? = nil
    ) -> some SQL.Query.Expression<Int> {
        SQL.Expression(
            regexp(
                "regexp_count",
                [String(pattern).queryFragment],
                [start.map(Self.literal), flags?.queryFragment],
                defaults: ["1", ""]
            ),
            as: Int.self
        )
    }

    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's regexp_instr.
    public func regexpInstr(
        _ pattern: some StringProtocol,
        start: Cardinal? = nil,
        occurrence: Cardinal? = nil,
        flags: String? = nil
    ) -> some SQL.Query.Expression<Int> {
        SQL.Expression(
            regexp(
                "regexp_instr",
                [String(pattern).queryFragment],
                [start.map(Self.literal), occurrence.map(Self.literal), nil, flags?.queryFragment],
                defaults: ["1", "1", "0", ""]
            ),
            as: Int.self
        )
    }

    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's regexp_replace.
    public func regexpReplace(
        _ pattern: some StringProtocol,
        _ replacement: some StringProtocol,
        start: Cardinal? = nil,
        occurrence: Cardinal? = nil,
        flags: String? = nil
    ) -> some SQL.Query.Expression<String> {
        SQL.Expression(
            regexp(
                "regexp_replace",
                [String(pattern).queryFragment, String(replacement).queryFragment],
                start == nil && occurrence == nil
                    ? [flags?.queryFragment]
                    : [start.map(Self.literal), occurrence.map(Self.literal), flags?.queryFragment],
                defaults: ["1", flags?.contains("g") == true ? "0" : "1", ""]
            ),
            as: String.self
        )
    }

    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's regexp_substr.
    public func regexpSubstr(
        _ pattern: some StringProtocol,
        start: Cardinal? = nil,
        occurrence: Cardinal? = nil,
        flags: String? = nil
    ) -> some SQL.Query.Expression<String?> {
        SQL.Expression(
            regexp(
                "regexp_substr",
                [String(pattern).queryFragment],
                [start.map(Self.literal), occurrence.map(Self.literal), flags?.queryFragment],
                defaults: ["1", "1", ""]
            ),
            as: String?.self
        )
    }

    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's regexp_matches.
    public func regexpMatches(
        _ pattern: String,
        flags: String = "g"
    ) -> some SQL.Query.Expression<PostgreSQL.Array<String>> {
        SQL.Expression(
            "regexp_matches(\(self), \(bind: pattern), \(bind: flags))",
            as: PostgreSQL.Array<String>.self
        )
    }

    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's regexp_split_to_table.
    public func regexpSplitToTable(
        _ pattern: String,
        flags: String? = nil
    ) -> some SQL.Query.Expression<String> {
        SQL.Expression(
            "regexp_split_to_table(\(([queryFragment, pattern.queryFragment] + (flags.map { [$0.queryFragment] } ?? [])).joined(separator: ", ")))",
            as: String.self
        )
    }

    private static func literal(_ value: Cardinal) -> ISO.`9075`.Fragment {
        "\(raw: value.description)"
    }

    private func matching(
        _ operator: String,
        _ pattern: some StringProtocol,
        escape: Character? = nil
    ) -> SQL.Expression<Bool> {
        let clause: ISO.`9075`.Fragment = escape.map { " ESCAPE \(bind: String($0))" } ?? ""
        return SQL.Expression(
            "(\(self) \(raw: `operator`) \(bind: String(pattern))\(clause))",
            as: Bool.self
        )
    }

    private func regexp(
        _ name: String,
        _ arguments: [ISO.`9075`.Fragment],
        _ options: [ISO.`9075`.Fragment?],
        defaults: [ISO.`9075`.Fragment]
    ) -> ISO.`9075`.Fragment {
        "\(raw: name)(\(([queryFragment] + arguments + Self.positional(options, defaults: defaults)).joined(separator: ", ")))"
    }

    /// The positional arguments up to the last one given, each missing one replaced by its default.
    private static func positional(
        _ options: [ISO.`9075`.Fragment?],
        defaults: [ISO.`9075`.Fragment]
    ) -> [ISO.`9075`.Fragment] {
        zip(options, defaults).prefix((options.lastIndex { $0 != nil } ?? -1) + 1).map { $0 ?? $1 }
    }
}
