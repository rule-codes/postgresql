extension PostgreSQL {
    /// The access method of an index: how PostgreSQL stores it and which operators it serves.
    public enum Index: String, Sendable, Hashable, CaseIterable {
        /// A generalized inverted index, for the elements of a document: JSONB keys and values, the lexemes of a
        /// text search vector.
        case gin = "GIN"

        /// A generalized search tree, a smaller and lossy index of a text search vector.
        case gist = "GIST"

        /// A B-tree, for equality and order.
        case btree = "BTREE"
    }
}
