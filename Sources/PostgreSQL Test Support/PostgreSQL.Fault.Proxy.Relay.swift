#if PostgresNIO && !os(Windows)
    internal import PostgreSQL
    internal import NIOCore

    extension PostgreSQL.Fault.Proxy {
        /// Passes what one side of a ``Link`` reads to the other side, until the link is silenced; then drops it.
        final class Relay: Sendable {
            let link: Link
            let partner: (any Channel)?
            let isClient: Bool

            init(link: Link, toward partner: (any Channel)?, isClient: Bool = true) {
                self.link = link
                self.partner = partner
                self.isClient = isClient
            }
        }
    }

    extension PostgreSQL.Fault.Proxy.Relay: ChannelInboundHandler {
        typealias InboundIn = ByteBuffer
        typealias OutboundOut = ByteBuffer

        func channelRead(context: ChannelHandlerContext, data: NIOAny) {
            guard !link.isSilenced, let partner else { return }
            partner.writeAndFlush(unwrapInboundIn(data), promise: nil)
        }

        /// The client's end closes the server's end. The server's end closes the client's only while the link
        /// forwards: a silent path carries no close either.
        func channelInactive(context: ChannelHandlerContext) {
            if isClient || !link.isSilenced {
                partner?.close(promise: nil)
            }
            context.fireChannelInactive()
        }

        func errorCaught(context: ChannelHandlerContext, error: any Swift.Error) {
            context.close(promise: nil)
        }
    }
#endif
