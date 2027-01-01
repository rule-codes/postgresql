#if Socket && !os(Windows)
    import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import SQL
    import Standard_Library_Extensions_Test_Support
    import Testing

    extension `Live Tests` {
        @Suite(.serialized, .hang, .postgreSQL(setUp: []))
        struct `Live search` {
            @Test func `each language's configuration reduces a plural to its stem`() async throws {
                for (configuration, plural, singular) in [
                    (PostgreSQL.Search.Configuration.dutch, "boeken", "boek"),
                    (.german, "Katzen", "Katze"),
                    (.french, "maisons", "maison"),
                    (.spanish, "gatos", "gato"),
                ] {
                    let query = SQL.Expression(
                        "plainto_tsquery(\(text: configuration.name)::regconfig, \(text: singular))",
                        as: PostgreSQL.Search.Query.self
                    )
                    #expect(try await Fixtures.value(of: plural.matches(query, configuration: configuration)), "\(configuration.name)")
                }
            }

            @Test func `a headline takes every option`() async throws {
                let options = PostgreSQL.Search.Headline(
                    selection: .init(start: "[", stop: "]"),
                    words: .init(minimum: 1, maximum: 3, short: 1),
                    highlightAll: false,
                    fragments: .init(maximum: 1, delimiter: " | ")
                )
                let headline = "one two three cat four five six".headline(
                    PostgreSQL.Search.Query("cat"),
                    options: options,
                    configuration: .simple
                )
                #expect(try await Fixtures.value(of: headline).contains("[cat]"))
            }

            @Test func `queries join with or, vectors concatenate, and a rank counts unique words`() async throws {
                let cat = PostgreSQL.Search.Query("cat")
                let dog = PostgreSQL.Search.Query("dog")
                let vector = PostgreSQL.Search.Vector("cat:1")
                #expect(try await Fixtures.value(of: vector.matches(dog.or(cat))))
                #expect(try await Fixtures.value(of: vector.matches(cat.and(dog))) == false)
                #expect(try await Fixtures.value(of: vector.concatenated(with: PostgreSQL.Search.Vector("dog:2")).matches(cat.and(dog))))
                let words = PostgreSQL.Search.Vector("cat:1 dog:2 eel:3")
                let plain = try await Fixtures.value(of: words.rank(cat))
                let shorter = try await Fixtures.value(of: words.rank(cat, normalization: .logarithmic.unique))
                #expect(shorter != plain)
            }
        }
    }
#endif
