#if PostgresNIO && !os(Windows)
    internal import NIOCore
    internal import PostgreSQL_SQL

    extension PostgreSQL.Proxy {
        final class Relay: Sendable {
            let link: Link
            let partner: (any Channel)?
            let isClient: Bool

            init(link: Link) {
                self.link = link
                self.partner = nil
                self.isClient = true
            }

            init(link: Link, toward partner: some Channel, isClient: Bool = true) {
                self.link = link
                self.partner = partner
                self.isClient = isClient
            }
        }
    }

    extension PostgreSQL.Proxy.Relay: ChannelInboundHandler {
        typealias InboundIn = ByteBuffer
        typealias OutboundOut = ByteBuffer

        func channelRead(context: ChannelHandlerContext, data: NIOAny) {
            guard !link.isSilenced, let partner else { return }
            partner.writeAndFlush(unwrapInboundIn(data), promise: nil)
        }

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
