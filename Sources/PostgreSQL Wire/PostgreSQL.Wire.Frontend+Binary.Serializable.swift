public import Binary
public import Byte

extension PostgreSQL.Wire.Frontend: Binary.Serializable {
    public static func serialize<Buffer: RangeReplaceableCollection>(
        _ message: borrowing Self,
        into buffer: inout Buffer
    ) where Buffer.Element == Byte {
        var body: [Byte] = []
        let type: UInt8?
        switch copy message {
        case .startup(let version, let parameters):
            type = nil
            body.appendWire(version.code)
            for parameter in parameters {
                body.appendWire(parameter.name)
                body.appendWire(parameter.value)
            }
            body.append(Byte(bitPattern: 0))

        case .sslRequest:
            type = nil
            body.appendWire(sslCode)

        case .gssEncryptionRequest:
            type = nil
            body.appendWire(gssCode)

        case .cancel(let process, let key):
            type = nil
            body.appendWire(cancelCode)
            body.appendWire(process)
            body.append(contentsOf: key)

        case .password(let password):
            type = 0x70
            body.appendWire(password)

        case .saslInitial(let mechanism, let data):
            type = 0x70
            body.appendWire(mechanism)
            body.appendWire(value: data)

        case .saslResponse(let data), .gssResponse(let data):
            type = 0x70
            body.append(contentsOf: data)

        case .query(let query):
            type = 0x51
            body.appendWire(query)

        case .parse(let statement, let query, let kinds):
            type = 0x50
            body.appendWire(statement)
            body.appendWire(query)
            body.appendWire(Int16(truncatingIfNeeded: kinds.count))
            for kind in kinds { body.appendWire(kind.oid) }

        case .bind(let portal, let statement, let formats, let values, let results):
            type = 0x42
            body.appendWire(portal)
            body.appendWire(statement)
            body.appendWire(Int16(truncatingIfNeeded: formats.count))
            for format in formats { body.appendWire(format.code) }
            body.appendWire(Int16(truncatingIfNeeded: values.count))
            for value in values { body.appendWire(value: value) }
            body.appendWire(Int16(truncatingIfNeeded: results.count))
            for format in results { body.appendWire(format.code) }

        case .describe(let handle):
            type = 0x44
            body.appendWire(handle: handle)

        case .execute(let portal, let limit):
            type = 0x45
            body.appendWire(portal)
            body.appendWire(limit)

        case .close(let handle):
            type = 0x43
            body.appendWire(handle: handle)

        case .sync:
            type = 0x53

        case .flush:
            type = 0x48

        case .functionCall(let function, let formats, let arguments, let result):
            type = 0x46
            body.appendWire(function)
            body.appendWire(Int16(truncatingIfNeeded: formats.count))
            for format in formats { body.appendWire(format.code) }
            body.appendWire(Int16(truncatingIfNeeded: arguments.count))
            for argument in arguments { body.appendWire(value: argument) }
            body.appendWire(result.code)

        case .copyData(let data):
            type = 0x64
            body.append(contentsOf: data)

        case .copyDone:
            type = 0x63

        case .copyFail(let reason):
            type = 0x66
            body.appendWire(reason)

        case .terminate:
            type = 0x58
        }
        buffer.appendWire(type: type.map(Byte.init(bitPattern:)), body: body)
    }
}
