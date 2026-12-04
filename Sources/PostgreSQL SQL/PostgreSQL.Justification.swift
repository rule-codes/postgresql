extension PostgreSQL {
    /// What `justify_*` moves into the next larger unit of an interval.
    public enum Justification: String, Sendable, Hashable, CaseIterable {
        /// Each 30 days become a month: `justify_days`.
        case days

        /// Each 24 hours become a day: `justify_hours`.
        case hours

        /// Both, and the signs of the parts agree: `justify_interval`.
        case interval
    }
}
