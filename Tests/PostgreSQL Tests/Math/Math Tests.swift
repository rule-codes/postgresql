import Cardinal
import Difference
import ISO_9075_2
import PostgreSQL
import PostgreSQL_SQL
import SQL
import SQL_Macros
import Testing

@Suite struct `Math Tests` {}

extension `Math Tests` {
    @Suite struct `Math functions` {
        let measurement = Fixtures.Measurement.columns
        let number = Fixtures.Number.columns

        @Test func `constants and randomness take no arguments`() throws {
            #expect(try PostgreSQL().render(PostgreSQL.Math.pi().fragment).sql == "pi()")
            #expect(try PostgreSQL().render(PostgreSQL.Math.random().fragment).sql == "random()")
            #expect(
                try PostgreSQL().render(PostgreSQL.Math.setseed(0.5).fragment)
                    == ISO.`9075`.`2`.Rendering(
                        sql: "setseed($1)",
                        values: [.double(0.5)]
                    )
            )
        }

        @Test func `rounding functions wrap the expression`() throws {
            #expect(try PostgreSQL().render(measurement.value.ceil().fragment).sql == #"ceil("measurements"."value")"#)
            #expect(try PostgreSQL().render(measurement.value.ceiling().fragment).sql == #"ceiling("measurements"."value")"#)
            #expect(try PostgreSQL().render(measurement.value.floor().fragment).sql == #"floor("measurements"."value")"#)
            #expect(try PostgreSQL().render(measurement.value.trunc().fragment).sql == #"trunc("measurements"."value")"#)
            #expect(try PostgreSQL().render(measurement.value.sign().fragment).sql == #"sign("measurements"."value")"#)
        }

        @Test func `rounding goes through numeric and returns double precision`() throws {
            #expect(
                try PostgreSQL().render(measurement.value.round(2).fragment)
                    == ISO.`9075`.`2`.Rendering(
                        sql: #"CAST(round(CAST("measurements"."value" AS NUMERIC), CAST($1 AS INTEGER)) AS DOUBLE PRECISION)"#,
                        values: [.int(2)]
                    )
            )
            #expect(
                try PostgreSQL().render(measurement.value.round().fragment).sql
                    == #"CAST(round(CAST("measurements"."value" AS NUMERIC)) AS DOUBLE PRECISION)"#
            )
        }

        @Test func `an unbounded limit is ALL`() throws {
            #expect(try PostgreSQL().render(Fixtures.Measurement.offset(5).select(\.value).query).sql.hasSuffix("LIMIT ALL OFFSET $1"))
        }

        @Test func `truncation to decimal places goes through numeric`() throws {
            let rendering = try PostgreSQL().render(measurement.value.trunc(decimalPlaces: 2).fragment)
            #expect(rendering == ISO.`9075`.`2`.Rendering(sql: #"trunc(CAST("measurements"."value" AS NUMERIC), 2)"#, values: []))
        }

        @Test func `integer division binds a value divisor`() throws {
            let rendering = try PostgreSQL().render(number.value.div(10).fragment)
            #expect(rendering == ISO.`9075`.`2`.Rendering(sql: #"div("numbers"."value", $1)"#, values: [.int(10)]))
        }

        @Test func `number theory functions take two expressions`() throws {
            #expect(
                try PostgreSQL().render(number.value.gcd(number.divisor).fragment).sql
                    == #"gcd("numbers"."value", "numbers"."divisor")"#
            )
            #expect(
                try PostgreSQL().render(number.value.lcm(number.divisor).fragment).sql
                    == #"lcm("numbers"."value", "numbers"."divisor")"#
            )
            #expect(try PostgreSQL().render(number.value.factorial().fragment).sql == #"factorial("numbers"."value")"#)
        }

        @Test func `exponential functions render their names`() throws {
            #expect(
                try PostgreSQL().render(measurement.value.power(2.0).fragment)
                    == ISO.`9075`.`2`.Rendering(
                        sql: #"power("measurements"."value", $1)"#,
                        values: [.double(2)]
                    )
            )
            #expect(try PostgreSQL().render(measurement.value.sqrt().fragment).sql == #"sqrt("measurements"."value")"#)
            #expect(try PostgreSQL().render(measurement.value.cbrt().fragment).sql == #"cbrt("measurements"."value")"#)
            #expect(try PostgreSQL().render(measurement.value.exp().fragment).sql == #"exp("measurements"."value")"#)
            #expect(try PostgreSQL().render(measurement.value.ln().fragment).sql == #"ln("measurements"."value")"#)
            #expect(try PostgreSQL().render(measurement.value.log10().fragment).sql == #"log10("measurements"."value")"#)
        }

        @Test func `a logarithm with a base goes through numeric`() throws {
            let rendering = try PostgreSQL().render(measurement.value.log(base: 2.0).fragment)
            #expect(rendering == ISO.`9075`.`2`.Rendering(sql: #"log(CAST($1 AS NUMERIC), CAST("measurements"."value" AS NUMERIC))"#, values: [.double(2)]))
        }

        @Test func `trigonometric functions render their names`() throws {
            #expect(try PostgreSQL().render(measurement.angle.sin().fragment).sql == #"sin("measurements"."angle")"#)
            #expect(try PostgreSQL().render(measurement.angle.acosh().fragment).sql == #"acosh("measurements"."angle")"#)
            #expect(try PostgreSQL().render(measurement.angle.degrees().fragment).sql == #"degrees("measurements"."angle")"#)
            #expect(
                try PostgreSQL().render(measurement.angle.atan2(measurement.value).fragment).sql
                    == #"atan2("measurements"."angle", "measurements"."value")"#
            )
        }

        @Test func `numeric-only functions cast a double to numeric`() throws {
            #expect(
                try PostgreSQL().render(measurement.value.div(measurement.angle).fragment).sql
                    == #"div(CAST("measurements"."value" AS NUMERIC), CAST("measurements"."angle" AS NUMERIC))"#
            )
            #expect(
                try PostgreSQL().render(measurement.value.mod(measurement.angle).fragment).sql
                    == #"mod(CAST("measurements"."value" AS NUMERIC), CAST("measurements"."angle" AS NUMERIC))"#
            )
            #expect(
                try PostgreSQL().render(measurement.value.scale().fragment).sql
                    == #"scale(CAST("measurements"."value" AS NUMERIC))"#
            )
            #expect(
                try PostgreSQL().render(measurement.value.scale(.minimum).fragment).sql
                    == #"min_scale(CAST("measurements"."value" AS NUMERIC))"#
            )
            #expect(
                try PostgreSQL().render(measurement.value.trimmed().fragment).sql
                    == #"trim_scale(CAST("measurements"."value" AS NUMERIC))"#
            )
        }

        @Test func `integer division and modulo stay integral`() throws {
            #expect(
                try PostgreSQL().render(number.value.mod(number.divisor).fragment).sql
                    == #"mod("numbers"."value", "numbers"."divisor")"#
            )
        }

        @Test func `a width bucket inlines its bucket count`() throws {
            let rendering = try PostgreSQL().render(measurement.value.bucket(from: 0.0, to: 10.0, of: 5).fragment)
            #expect(
                rendering
                    == ISO.`9075`.`2`.Rendering(
                        sql: #"width_bucket("measurements"."value", $1, $2, 5)"#,
                        values: [.double(0), .double(10)]
                    )
            )
        }

        @Test func `degree-based trigonometry renders its names`() throws {
            #expect(try PostgreSQL().render(measurement.angle.sin(.degrees).fragment).sql == #"sind("measurements"."angle")"#)
            #expect(
                try PostgreSQL().render(measurement.angle.atan2(measurement.value, .degrees).fragment).sql
                    == #"atan2d("measurements"."angle", "measurements"."value")"#
            )
        }

        @Test func `random numbers in a range bind their bounds`() throws {
            #expect(
                try PostgreSQL().render(PostgreSQL.Math.random(in: 1...6).fragment)
                    == ISO.`9075`.`2`.Rendering(
                        sql: "random($1, $2)",
                        values: [.int(1), .int(6)]
                    )
            )
            #expect(try PostgreSQL().render(PostgreSQL.Math.random(mean: 0, deviation: 1).fragment).sql == "random_normal($1, $2)")
        }
    }
}
