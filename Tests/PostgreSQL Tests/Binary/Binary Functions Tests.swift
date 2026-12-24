import ISO_9075_2
import PostgreSQL
import PostgreSQL_SQL
import SQL
import SQL_Macros
import Testing

extension `Binary Tests` {
    @Suite struct `Binary string functions` {
        @Test func `encode inlines the encoding`() throws {
            #expect(
                try PostgreSQL().render(Fixtures.Attachment.columns.content.encode(.hex).fragment)
                    == ISO.`9075`.`2`.Rendering(
                        sql: #"encode("attachments"."content", 'hex')"#,
                        values: []
                    )
            )
        }

        @Test func `decode inlines the encoding`() throws {
            #expect(try PostgreSQL().render(Fixtures.Attachment.columns.digest.decode(.base64).fragment).sql == #"decode("attachments"."digest", 'base64')"#)
        }
    }
}
