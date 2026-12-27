import Byte
import Testing

@testable import PostgreSQL_Wire

@Suite
struct `RangeReplaceableCollection where Element is Byte Tests` {
    @Test
    func `the greatest length of the protocol is written in four bytes`() {
        var bytes: [Byte] = []
        bytes.appendWire(length: 2_147_483_647)
        #expect(bytes == [0x7F, 0xFF, 0xFF, 0xFF].map(Byte.init(bitPattern:)))
    }

    #if !os(iOS) && !os(tvOS) && !os(watchOS) && !os(visionOS) && !os(Android)
        @Test
        func `a length the protocol cannot say stops the process`() async {
            await #expect(processExitsWith: .failure) {
                var bytes: [Byte] = []
                bytes.appendWire(length: 2_147_483_648)
            }
        }
    #endif
}
