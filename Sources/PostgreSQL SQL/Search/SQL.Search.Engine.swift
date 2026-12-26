internal import ISO_9075_2
public import SQL

extension SQL.Search.Engine {
    public static func postgresql(_ configuration: PostgreSQL.Search.Configuration) -> Self {
        let vector: @Sendable (SQL.Search.Column) -> ISO.`9075`.`2`.Fragment = { column in
            configuration.vector(column.reference)
        }
        let query: @Sendable (SQL.Search.Query.Group) -> ISO.`9075`.`2`.Fragment = { group in
            let parts: [ISO.`9075`.`2`.Fragment] = group.words.map { word in
                "websearch_to_tsquery(\(configuration.fragment), \(bind: word))"
            }
            return "(\(parts.joined(separator: " || ")))"
        }
        return Self(
            matching: { column, group in
                "(\(vector(column)) @@ \(query(group)))"
            },
            requiring: { column, group in
                "(numnode(\(query(group))) = 0 OR \(vector(column)) @@ \(query(group)))"
            },
            ranking: { column, group in
                "ts_rank(\(vector(column)), \(query(group)))"
            },
            highlighting: { column, group, words in
                let most = Swift.max(words, 2 as Cardinal)
                let options = "StartSel=\(SQL.Search.Snippet.open), StopSel=\(SQL.Search.Snippet.close), MaxWords=\(most), MinWords=\(most.rawValue / 2)"
                return "ts_headline(\(configuration.fragment), \(column.reference), \(query(group)), \(text: options))"
            },
            containing: { text, needle in
                "(strpos(\(text), \(bind: needle)) > 0)"
            },
            locating: { needle, text in
                "strpos(\(text), \(needle))"
            },
            indexing: .postgresql(configuration)
        )
    }
}
