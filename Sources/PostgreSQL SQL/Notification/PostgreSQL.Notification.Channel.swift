public import ISO_9075_2
public import ISO_9075_3
public import SQL

extension PostgreSQL.Notification {
    public struct Channel<Payload> {
        let identifier: PostgreSQL.Identifier
        let encoding: @Sendable (Payload) -> ISO.`9075`.`2`.Fragment
        let decoding: @Sendable (String) throws(ISO.`9075`.`3`.Error) -> Payload

        init(
            _ identifier: PostgreSQL.Identifier,
            encode: @escaping @Sendable (Payload) -> ISO.`9075`.`2`.Fragment,
            decode: @escaping @Sendable (String) throws(ISO.`9075`.`3`.Error) -> Payload
        ) {
            self.identifier = identifier
            self.encoding = encode
            self.decoding = decode
        }
    }
}

extension PostgreSQL.Notification.Channel: Sendable {}

extension PostgreSQL.Notification.Channel {
    public var name: String { identifier.text }
}

extension PostgreSQL.Notification.Channel where Payload == String {
    public init(_ name: PostgreSQL.Identifier) {
        self.init(name, encode: { "\(ISO.`9075`.`2`.Value.text($0))" }, decode: { $0 })
    }
}

extension PostgreSQL.Notification.Channel where Payload: Codable & SendableMetatype {
    public init(json name: PostgreSQL.Identifier) {
        self.init(
            name,
            encode: { "\(PostgreSQL.JSONB($0).textBinding)" },
            decode: { payload throws(ISO.`9075`.`3`.Error) in
                do throws(SQL.Query.Decoding.Error) {
                    return try PostgreSQL.JSONB<Payload>(text: payload).document
                } catch {
                    throw .decoding("\(error) in a notification on \(name.text)")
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
    public init<On: SQL.Table>(changes name: PostgreSQL.Identifier) where Payload == PostgreSQL.Notification.Change<On>, On.QueryOutput == On {
        self.init(
            name,
            encode: { change in
                "json_build_object('operation', \(bind: change.operation.rawValue), 'new', \(PostgreSQL.Notification.Change<On>.json(change.new)), 'old', \(PostgreSQL.Notification.Change<On>.json(change.old)))::text"
            },
            decode: { payload throws(ISO.`9075`.`3`.Error) in
                do throws(SQL.Query.Decoding.Error) {
                    return try PostgreSQL.Notification.Change<On>(json: payload)
                } catch {
                    throw .decoding("\(error) in a notification on \(name.text)")
                }
            }
        )
    }
}

extension PostgreSQL.Notification.Channel {
    public func function<On: SQL.Table>(on table: On.Type) -> PostgreSQL.Function
    where Payload == PostgreSQL.Notification.Change<On> {
        PostgreSQL.Function(PostgreSQL.Identifier(fitting: "\(On.primary.name)_\(name)_notify"), schema: On.primary.schema)
    }

    public func trigger<On: SQL.Table>(
        on table: On.Type,
        _ events: [PostgreSQL.Trigger<On>.Event] = [.insert, .update, .delete],
        timing: PostgreSQL.Trigger<On>.Timing = .after
    ) -> PostgreSQL.Trigger<On>
    where Payload == PostgreSQL.Notification.Change<On> {
        PostgreSQL.Trigger(PostgreSQL.Identifier(fitting: "\(On.primary.name)_\(name)_trigger"), timing, events, executing: function(on: table))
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

    private func body(rows: PostgreSQL.Notification.Rows) -> String {
        let old = rows == .both ? ", 'old', CASE WHEN TG_OP <> 'INSERT' THEN row_to_json(OLD) END" : ""
        return """
            DECLARE
              payload text := json_build_object('operation', TG_OP, 'new', CASE WHEN TG_OP <> 'DELETE' THEN row_to_json(NEW) END\(old))::text;
            BEGIN
              IF octet_length(payload) >= 8000 THEN
                payload := json_build_object('operation', TG_OP)::text;
              END IF;
              PERFORM pg_notify(\(ISO.`9075`.`2`.Literal.character(name)), payload);
              RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
            END;
            """
    }
}
