extension PostgreSQL {
    /// What a statistic describes: the whole population of the rows it aggregates, or a sample of a larger one.
    public enum Basis: Sendable, Hashable, CaseIterable {
        /// The rows are the whole population: `stddev_pop`, `var_pop`, `covar_pop`.
        case population

        /// The rows are a sample: `stddev_samp`, `var_samp`, `covar_samp`.
        case sample
    }
}

extension PostgreSQL.Basis {
    var suffix: String {
        switch self {
        case .population: "pop"
        case .sample: "samp"
        }
    }
}
