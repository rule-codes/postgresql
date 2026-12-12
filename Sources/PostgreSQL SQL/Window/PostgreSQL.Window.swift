public import Cardinal
internal import ISO_9075

extension PostgreSQL {
    public enum Window {}
}

extension PostgreSQL.Window {
    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's row_number.
    public static func rowNumber() -> Function<Int> {
        Self.functions.rowNumber
    }

    public static func rank() -> Function<Int> {
        Self.functions.rank
    }

    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's dense_rank.
    public static func denseRank() -> Function<Int> {
        Self.functions.denseRank
    }

    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's percent_rank.
    public static func percentRank() -> Function<Double> {
        Self.functions.percentRank
    }

    // swift-linter:disable:next compound identifier
    // REASON: PostgreSQL's cume_dist.
    public static func cumeDist() -> Function<Double> {
        Self.functions.cumeDist
    }

    private static let functions = (
        rowNumber: Function<Int>("row_number"),
        rank: Function<Int>("rank"),
        denseRank: Function<Int>("dense_rank"),
        percentRank: Function<Double>("percent_rank"),
        cumeDist: Function<Double>("cume_dist")
    )

    public static func ntile(_ buckets: Cardinal) -> Function<Int> {
        precondition(buckets > 0, "ntile buckets must be positive")
        return Function("ntile", ["\(raw: buckets.description)"])
    }
}
