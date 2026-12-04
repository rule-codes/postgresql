extension PostgreSQL {
    /// Which scale of a numeric value: the digits after the point as stored, or the fewest that represent it.
    public enum Scale: Sendable, Hashable, CaseIterable {
        /// The digits after the point as the value is stored: `scale`.
        case stored

        /// The fewest digits after the point that represent the value exactly: `min_scale`.
        case minimum
    }
}
