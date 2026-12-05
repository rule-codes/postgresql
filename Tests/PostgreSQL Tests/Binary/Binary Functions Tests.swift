import ISO_9075_Foundation
import PostgreSQL
import SQL
import SQL_Macros
import Testing

extension `Binary Tests` {
    @Suite struct `Binary string functions` {
        @Test func `encode inlines the encoding`() throws {
            #expect(
                try PostgreSQL().render(Fixtures.Attachment.columns.content.encode(.hex).queryFragment)
                    == ISO.`9075`.Rendering(
                        sql: #"encode("attachments"."content", 'hex')"#,
                        values: []
                    )
            )
        }

        @Test func `decode inlines the encoding`() throws {
            #expect(try PostgreSQL().render(Fixtures.Attachment.columns.digest.decode(.base64).queryFragment).sql == #"decode("attachments"."digest", 'base64')"#)
        }
    }
}
