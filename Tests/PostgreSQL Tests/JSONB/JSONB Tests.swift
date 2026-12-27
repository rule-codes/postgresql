import ISO_9075_2
import ISO_9075_3
import PostgreSQL_SQL
import SQL
import Testing

@Suite struct `JSONB Tests` {
    struct Unwritable: Codable {
        func encode(to encoder: any Encoder) throws {
            throw EncodingError.invalidValue(self, EncodingError.Context(codingPath: [], debugDescription: "it has no form"))
        }
    }

    @Test func `a document that has no JSON fails the statement that binds it`() throws {
        #expect(throws: ISO.`9075`.`2`.Value.Failure.self) { try PostgreSQL().render(PostgreSQL.JSONB(Unwritable()).fragment) }
        let notify = PostgreSQL.Notification.Channel<Unwritable>(json: try PostgreSQL.Identifier("a")).notify(Unwritable()).query
        #expect(throws: ISO.`9075`.`2`.Value.Failure.self) { try PostgreSQL().render(notify) }
    }

    @Test func `JSON of another shape is refused`() throws {
        let channel = PostgreSQL.Notification.Channel<[String: Int]>(json: try PostgreSQL.Identifier("counts"))
        #expect(throws: ISO.`9075`.`3`.Error.self) { try channel.decode("[1]") }
    }
}
