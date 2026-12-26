internal import ISO_9075_2
public import SQL

extension SQL.Search.Engine.Indexing {
    public static func postgresql(_ configuration: PostgreSQL.Search.Configuration) -> Self {
        Self(
            key: "BIGINT PRIMARY KEY",
            collation: "COLLATE \"C\"",
            columns: { _ in
                """
                , "stems" TSVECTOR GENERATED ALWAYS AS (\
                setweight(\(configuration.vector("\"title\"")), 'A') || \
                setweight(\(configuration.vector("\"secondary\"")), 'B') || \
                \(configuration.vector("\"body\""))) STORED
                """
            },
            stems: { index in
                ["CREATE INDEX \(quote: "\(index.name)_stems") ON \(quote: index.name) USING GIN (\"stems\")"]
            },
            stemmed: { index, field, word in
                let query: ISO.`9075`.`2`.Fragment = "plainto_tsquery(\(configuration.fragment), \(bind: word))"
                let matched: ISO.`9075`.`2`.Fragment = "SELECT \"key\" FROM \(quote: index.name) WHERE \"stems\" @@ \(query)"
                return switch field {
                case .title: "\(matched) AND ts_filter(\"stems\", '{a}') @@ \(query)"
                case .secondary: "\(matched) AND ts_filter(\"stems\", '{b}') @@ \(query)"
                case .text: matched
                }
            }
        )
    }
}
