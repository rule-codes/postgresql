extension PostgreSQL {
    /// A statistic of the least-squares line that a regression aggregate fits to pairs of values.
    public enum Regression: String, Sendable, Hashable, CaseIterable {
        /// The slope of the line: `regr_slope`.
        case slope

        /// Where the line crosses the y-axis: `regr_intercept`.
        case intercept

        /// The square of the correlation coefficient: `regr_r2`.
        case determination = "r2"
    }
}
