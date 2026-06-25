import Testing

@testable import SSHTunnelManager

@Suite struct ReconnectDelayTests {
    @Test func backoffGrowsExponentially() {
        #expect(TunnelManager.reconnectDelay(attempt: 1) == 2)
        #expect(TunnelManager.reconnectDelay(attempt: 2) == 4)
        #expect(TunnelManager.reconnectDelay(attempt: 3) == 8)
    }

    @Test func backoffIsCappedAtSixtySeconds() {
        #expect(TunnelManager.reconnectDelay(attempt: 6) == 60)  // 2^6 = 64, capped
        #expect(TunnelManager.reconnectDelay(attempt: 20) == 60)
    }

    @Test func backoffFloorsAttemptAtOne() {
        #expect(TunnelManager.reconnectDelay(attempt: 0) == 2)
        #expect(TunnelManager.reconnectDelay(attempt: -5) == 2)
    }
}
