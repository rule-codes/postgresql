public import Binary
public import Byte

extension PostgreSQL.Wire.Backend: Binary.Serializable {
    public static func serialize<Buffer: RangeReplaceableCollection>(
        _ message: borrowing Self,
        into buffer: inout Buffer
    ) where Buffer.Element == Byte {
        var body: [Byte] = []
        let type: UInt8
        switch copy message {
        case .ssl(let accepted):
            buffer.append(Byte(bitPattern: accepted ? 0x53 : 0x4E))
            return

        case .gss(let accepted):
            buffer.append(Byte(bitPattern: accepted ? 0x47 : 0x4E))
            return

        case .authentication(let authentication):
            type = 0x52
            body.appendWire(authentication.code)
            switch authentication {
            case .ok, .cleartext, .gss, .sspi: break
            case .md5(let salt): body.append(contentsOf: salt)
            case .gssContinue(let data), .saslContinue(let data), .saslFinal(let data): body.append(contentsOf: data)

            case .sasl(let mechanisms):
                for mechanism in mechanisms { body.appendWire(mechanism) }
                body.append(Byte(bitPattern: 0))
            }

        case .key(let process, let key):
            type = 0x4B
            body.appendWire(process)
            body.append(contentsOf: key)

        case .bindComplete: type = 0x32
        case .closeComplete: type = 0x33

        case .commandComplete(let tag):
            type = 0x43
            body.appendWire(tag)

        case .copyIn(let format, let columns):
            type = 0x47
            body.appendWire(copy: format, columns)

        case .copyOut(let format, let columns):
            type = 0x48
            body.appendWire(copy: format, columns)

        case .copyBoth(let format, let columns):
            type = 0x57
            body.appendWire(copy: format, columns)

        case .copyData(let data):
            type = 0x64
            body.append(contentsOf: data)

        case .copyDone: type = 0x63

        case .row(let values):
            type = 0x44
            body.appendWire(Int16(truncatingIfNeeded: values.count))
            for value in values { body.appendWire(value: value) }

        case .emptyQuery: type = 0x49

        case .error(let fields):
            type = 0x45
            body.appendWire(fields: fields)

        case .notice(let fields):
            type = 0x4E
            body.appendWire(fields: fields)

        case .functionResult(let value):
            type = 0x56
            body.appendWire(value: value)

        case .negotiate(let version, let unrecognized):
            type = 0x76
            body.appendWire(version.code)
            body.appendWire(Int32(truncatingIfNeeded: unrecognized.count))
            for option in unrecognized { body.appendWire(option) }

        case .noData: type = 0x6E

        case .notification(let process, let channel, let payload):
            type = 0x41
            body.appendWire(process)
            body.appendWire(channel)
            body.appendWire(payload)

        case .parameters(let kinds):
            type = 0x74
            body.appendWire(Int16(truncatingIfNeeded: kinds.count))
            for kind in kinds { body.appendWire(kind.oid) }

        case .parameter(let parameter):
            type = 0x53
            body.appendWire(parameter.name)
            body.appendWire(parameter.value)

        case .parseComplete: type = 0x31
        case .portalSuspended: type = 0x73

        case .ready(let transaction):
            type = 0x5A
            body.append(Byte(bitPattern: transaction.status))

        case .columns(let columns):
            type = 0x54
            body.appendWire(Int16(truncatingIfNeeded: columns.count))
            for column in columns {
                body.appendWire(column.name)
                body.appendWire(column.table)
                body.appendWire(column.attribute)
                body.appendWire(column.kind.oid)
                body.appendWire(column.size)
                body.appendWire(column.modifier)
                body.appendWire(column.format.code)
            }
        }
        buffer.appendWire(type: Byte(bitPattern: type), body: body)
    }
}
