#if Socket && !os(Windows)
    import ISO_9075_2
    import PostgreSQL
    import PostgreSQL_SQL
    import PostgreSQL_Test_Support
    import SQL
    import Standard_Library_Extensions_Test_Support
    import Testing

    extension `Live Tests` {
        @Suite(.serialized, .hang, .postgreSQL(setUp: []))
        struct `Live math` {
            func near(_ expression: some SQL.Query.Expression<Double>, _ expected: Double) async throws {
                let value = try await Fixtures.value(of: expression)
                #expect(abs(value - expected) < 1e-9, "\(value) instead of \(expected)")
            }

            @Test func `the error function and its complement add up as PostgreSQL computes them`() async throws {
                try await near(1.0.erf(), 0.842_700_792_949_714_9)
                try await near(1.0.erfc(), 0.157_299_207_050_285_1)
            }

            @Test func `angles are radians unless degrees are asked for`() async throws {
                let pi = 3.141_592_653_589_793
                try await near(180.0.radians(), pi)
                try await near(0.0.cos(), 1)
                try await near(60.0.cos(.degrees), 0.5)
                try await near(45.0.tan(.degrees), 1)
                try await near(45.0.cot(.degrees), 1)
                try await near(1.0.asin(), pi / 2)
                try await near(1.0.asin(.degrees), 90)
                try await near(0.0.acos(), pi / 2)
                try await near(1.0.atan(), pi / 4)
            }

            @Test func `the hyperbolic functions and their inverses answer as the server computes them`() async throws {
                try await near(1.0.sinh(), 1.175_201_193_643_801_4)
                try await near(1.0.cosh(), 1.543_080_634_815_243_7)
                try await near(1.0.tanh(), 0.761_594_155_955_764_9)
                try await near(1.0.asinh(), 0.881_373_587_019_543)
                try await near(0.5.atanh(), 0.549_306_144_334_054_9)
            }

            @Test func `a random integer of a range of one number is that number`() async throws {
                #expect(try await Fixtures.value(of: PostgreSQL.Math.random(in: 7...7)) == 7)
                #expect(try await Fixtures.value(of: PostgreSQL.Math.random(in: 0.5...0.5)) == 0.5)
            }

            @Test func `greatest and least take three and four values`() async throws {
                #expect(try await Fixtures.value(of: PostgreSQL.Comparison.greatest(1, 3, 2)) == 3)
                #expect(try await Fixtures.value(of: PostgreSQL.Comparison.greatest(1, 3, 2, 4)) == 4)
                #expect(try await Fixtures.value(of: PostgreSQL.Comparison.least(2, 1)) == 1)
                #expect(try await Fixtures.value(of: PostgreSQL.Comparison.least(2, 1, 3)) == 1)
                #expect(try await Fixtures.value(of: PostgreSQL.Comparison.least(2, 1, 3, 0)) == 0)
            }
        }
    }
#endif
