public import ISO_9075_2
public import ISO_9075_3
public import SQL

extension PostgreSQL.Notification {
    public struct Channel<Payload> {
        public let name: String
        let encoding: @Sendable (Payload) -> ISO.`9075`.`2`.Fragment
        let decoding: @Sendable (String) throws(ISO.`9075`.`3`.Error) -> Payload

        init(
            name: String,
            encode: @escaping @Sendable (Payload) -> ISO.`9075`.`2`.Fragment,
            decode: @escaping @Sendable (String) throws(ISO.`9075`.`3`.Error) -> Payload
        ) {
            precondition(!name.isEmpty, "a notification channel needs a name")
            precondition(name.utf8.count <= 63, "PostgreSQL truncates channel names beyond 63 bytes: \(name)")
            precondition(!name.contains("\"") && !name.contains("\u{0}"), "a channel name cannot hold a double quote or NUL: \(name)")
            self.name = name
            self.encoding = encode
            self.decoding = decode
        }
    }
}

extension PostgreSQL.Notification.Channel: Sendable {}

extension PostgreSQL.Notification.Channel where Payload == String {
    public init(_ name: String) {
        self.init(name: name, encode: { "\(ISO.`9075`.`2`.Value.text($0))" }, decode: { $0 })
    }
}

extension PostgreSQL.Notification.Channel where Payload: Codable & SendableMetatype {
    public init(json name: String) {
        self.init(
            name: name,
            encode: { "\(PostgreSQL.JSONB($0).textBinding)" },
            decode: { payload throws(ISO.`9075`.`3`.Error) in
                do throws(SQL.Query.Decoding.Error) {
                    return try PostgreSQL.JSONB<Payload>(text: payload).document
                } catch {
                    throw .decoding("\(error) in a notification on \(name)")
                }
            }
        )
    }
}

extension PostgreSQL.Notification.Channel {
    public func notify(_ payload: Payload) -> SQL.Expression<()> {
        SQL.Expression("SELECT pg_notify(\(bind: name), \(encoding(payload)))")
    }

    public func decode(_ payload: String) throws(ISO.`9075`.`3`.Error) -> Payload {
        try decoding(payload)
    }
}

extension PostgreSQL.Notification.Channel {
    public init<On: SQL.Table>(changes name: String) where Payload == PostgreSQL.Notification.Change<On>, On.QueryOutput == On {
        self.init(
            name: name,
            encode: { change in
                "json_build_object('operation', \(bind: change.operation.rawValue), 'new', \(PostgreSQL.Notification.Change<On>.json(change.new)), 'old', \(PostgreSQL.Notification.Change<On>.json(change.old)))::text"
            },
            decode: { payload throws(ISO.`9075`.`3`.Error) in
                do throws(SQL.Query.Decoding.Error) {
                    return try PostgreSQL.Notification.Change<On>(json: payload)
                } catch {
                    throw .decoding("\(error) in a notification on \(name)")
                }
            }
        )
    }
}

extension PostgreSQL.Notification.Channel {
    public func function<On: SQL.Table>(on table: On.Type) -> PostgreSQL.Function
    where Payload == PostgreSQL.Notification.Change<On> {
        PostgreSQL.Function(Self.bounded("\(On.primary.name)_\(name)_notify"), schema: On.primary.schema)
    }

    public func trigger<On: SQL.Table>(
        on table: On.Type,
        _ events: [PostgreSQL.Trigger<On>.Event] = [.insert, .update, .delete],
        timing: PostgreSQL.Trigger<On>.Timing = .after
    ) -> PostgreSQL.Trigger<On>
    where Payload == PostgreSQL.Notification.Change<On> {
        PostgreSQL.Trigger(Self.bounded("\(On.primary.name)_\(name)_trigger"), timing, events, executing: function(on: table))
    }

    public func install<On: SQL.Table>(
        on table: On.Type,
        _ events: [PostgreSQL.Trigger<On>.Event] = [.insert, .update, .delete],
        timing: PostgreSQL.Trigger<On>.Timing = .after,
        rows: PostgreSQL.Notification.Rows = .new
    ) -> [SQL.Expression<()>]
    where Payload == PostgreSQL.Notification.Change<On> {
        let notifying = trigger(on: table, events, timing: timing)
        return [
            function(on: table).create(body: body(rows: rows)),
            notifying.drop(missing: .ignored),
            notifying.create(),
        ]
    }

    public func uninstall<On: SQL.Table>(on table: On.Type) -> [SQL.Expression<()>]
    where Payload == PostgreSQL.Notification.Change<On> {
        [
            trigger(on: table).drop(missing: .ignored),
            function(on: table).drop(missing: .ignored),
        ]
    }

    static func bounded(_ name: String) -> String {
        guard name.utf8.count > 63 else { return name }
        var hash: UInt32 = 2_166_136_261
        for byte in name.utf8 {
            hash = (hash ^ UInt32(byte)) &* 16_777_619
        }
        var end = 54
        let bytes = Swift.Array(name.utf8)
        while bytes[end] & 0b1100_0000 == 0b1000_0000 {
            end -= 1
        }
        let digits = String(hash, radix: 16)
        return String(decoding: bytes[..<end], as: UTF8.self) + "_" + String(repeating: "0", count: 8 - digits.count) + digits
    }

    private func body(rows: PostgreSQL.Notification.Rows) -> String {
        let old = rows == .both ? ", 'old', CASE WHEN TG_OP <> 'INSERT' THEN row_to_json(OLD) END" : ""
        return """
            DECLARE
              payload text := json_build_object('operation', TG_OP, 'new', CASE WHEN TG_OP <> 'DELETE' THEN row_to_json(NEW) END\(old))::text;
            BEGIN
              IF octet_length(payload) >= 8000 THEN
                payload := json_build_object('operation', TG_OP)::text;
              END IF;
              PERFORM pg_notify('\(name.replacing("'", with: "''"))', payload);
              RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
            END;
            """
    }
}
