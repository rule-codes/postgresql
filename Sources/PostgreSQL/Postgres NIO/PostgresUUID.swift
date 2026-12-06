#if PostgresNIO && !os(Windows)
    package import IETF_RFC_4122
    package import NIOCore
    package import PostgresNIO

    /// A UUID as the engine binds and decodes it: its 16 bytes, as `uuid`.
    ///
    /// A type of the package's own, so that `IETF.RFC.4122.UUID` never conforms to the engine's protocols in public.
    package struct PostgresUUID: Sendable {
        package let uuid: IETF.RFC.`4122`.UUID

        package init(_ uuid: IETF.RFC.`4122`.UUID) {
            self.uuid = uuid
        }
    }

    extension PostgresUUID: PostgresNonThrowingEncodable, PostgresArrayEncodable {
        package static var psqlType: PostgresDataType { .uuid }

        package static var psqlFormat: PostgresFormat { .binary }

        package static var psqlArrayType: PostgresDataType { .uuidArray }

        package func encode<JSONEncoder: PostgresJSONEncoder>(
            into byteBuffer: inout ByteBuffer,
            context: PostgresEncodingContext<JSONEncoder>
        ) {
            let bytes = uuid.bytes
            byteBuffer.writeBytes([
                bytes.0, bytes.1, bytes.2, bytes.3, bytes.4, bytes.5, bytes.6, bytes.7,
                bytes.8, bytes.9, bytes.10, bytes.11, bytes.12, bytes.13, bytes.14, bytes.15,
            ])
        }
    }

    extension PostgresUUID: PostgresDecodable, PostgresArrayDecodable {
        package init<JSONDecoder: PostgresJSONDecoder>(
            from buffer: inout ByteBuffer,
            type: PostgresDataType,
            format: PostgresFormat,
            context: PostgresDecodingContext<JSONDecoder>
        ) throws(PostgresDecodingError.Code) {
            switch (type, format) {
            case (.uuid, .binary):
                guard buffer.readableBytes == 16, let bytes = buffer.readBytes(length: 16) else { throw .failure }
                self.init(
                    IETF.RFC.`4122`.UUID(
                        bytes: (
                            bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                            bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]
                        )
                    )
                )

            case (.uuid, .text):
                guard let text = buffer.readString(length: buffer.readableBytes) else { throw .failure }
                do throws(IETF.RFC.`4122`.UUID.Error) {
                    self.init(try IETF.RFC.`4122`.UUID(text))
                } catch {
                    throw .failure
                }

            default:
                throw .typeMismatch
            }
        }
    }
#endif
