#if PostgresNIO && !os(Windows)
    package import NIOCore
    package import PostgresNIO

    /// A `numeric` as the engine decodes it: its decimal digits as PostgreSQL writes them, to its scale.
    package struct PostgresNumeric: Sendable {
        package let digits: String
    }

    extension PostgresNumeric: PostgresDecodable {
        package init<JSONDecoder: PostgresJSONDecoder>(
            from buffer: inout ByteBuffer,
            type: PostgresDataType,
            format: PostgresFormat,
            context: PostgresDecodingContext<JSONDecoder>
        ) throws(PostgresDecodingError.Code) {
            guard type == .numeric else { throw .typeMismatch }
            switch format {
            case .text:
                guard let text = buffer.readString(length: buffer.readableBytes) else { throw .failure }
                self.digits = text

            case .binary:
                guard
                    let count = buffer.readInteger(as: Int16.self),
                    let weight = buffer.readInteger(as: Int16.self),
                    let sign = buffer.readInteger(as: UInt16.self),
                    let scale = buffer.readInteger(as: UInt16.self),
                    count >= 0,
                    buffer.readableBytes == Int(count) * 2
                else { throw .failure }
                var groups: [Int16] = []
                groups.reserveCapacity(Int(count))
                while let group = buffer.readInteger(as: Int16.self) {
                    groups.append(group)
                }
                switch sign {
                case 0x0000: self.digits = Self.text(groups, weight: Int(weight), scale: Int(scale))
                case 0x4000: self.digits = "-" + Self.text(groups, weight: Int(weight), scale: Int(scale))
                case 0xC000: self.digits = "NaN"
                case 0xD000: self.digits = "Infinity"
                case 0xF000: self.digits = "-Infinity"
                default: throw .failure
                }
            }
        }

        /// The decimal digits of base-10000 `groups`, the first of which stands for 10000 to the power `weight`,
        /// written to `scale` places after the point.
        private static func text(_ groups: [Int16], weight: Int, scale: Int) -> String {
            func group(_ index: Int) -> Int16 { groups.indices.contains(index) ? groups[index] : 0 }
            func padded(_ value: Int16) -> String {
                let digits = String(value)
                return String(repeating: "0", count: 4 - digits.count) + digits
            }
            var text = weight < 0 ? "0" : String(group(0))
            var whole = 1
            while whole <= weight {
                text += padded(group(whole))
                whole += 1
            }
            guard scale > 0 else { return text }
            var fraction = ""
            var index = weight + 1
            while fraction.count < scale {
                fraction += padded(group(index))
                index += 1
            }
            return text + "." + fraction.prefix(scale)
        }
    }
#endif
