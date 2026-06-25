import Testing

@testable import SSHTunnelManager

@Suite struct ErrorMappingTests {
    @Test func hostNotFound() {
        let err = TunnelError.fromSSHOutput(
            "ssh: Could not resolve hostname nosuchhost: nodename nor servname provided, or not known",
            exitCode: 255)
        #expect(err == .hostNotFound)
    }

    @Test func authenticationFailed() {
        let err = TunnelError.fromSSHOutput(
            "user@host: Permission denied (publickey,password).", exitCode: 255)
        #expect(err == .authenticationFailed)
    }

    @Test func portInUse() {
        let err = TunnelError.fromSSHOutput(
            "bind [127.0.0.1]:3000: Address already in use\nchannel_setup_fwd_listener_tcpip: cannot listen to port: 3000",
            exitCode: 255)
        #expect(err == .portInUse)
    }

    @Test func remoteServiceUnavailable() {
        let err = TunnelError.fromSSHOutput(
            "connect_to 127.0.0.1 port 3000: failed.\nchannel 3: open failed: connect failed: Connection refused",
            exitCode: 0)
        #expect(err == .remoteServiceUnavailable)
    }

    @Test func connectionTimeout() {
        let err = TunnelError.fromSSHOutput(
            "ssh: connect to host 192.0.2.1 port 22: Connection timed out", exitCode: 255)
        #expect(err == .connectionTimeout)
    }

    @Test func unexpectedExit() {
        let err = TunnelError.fromSSHOutput("", exitCode: 1)
        #expect(err == .exitedUnexpectedly(exitCode: 1))
    }

    @Test func hostKeyUnknown() {
        let err = TunnelError.fromSSHOutput("Host key verification failed.", exitCode: 255)
        #expect(err == .hostKeyUnknown)
    }

    @Test func permanentErrorsStopReconnect() {
        #expect(TunnelError.hostNotFound.isPermanent)
        #expect(TunnelError.authenticationFailed.isPermanent)
        #expect(TunnelError.hostKeyUnknown.isPermanent)
    }

    @Test func transientErrorsAllowReconnect() {
        #expect(!TunnelError.connectionTimeout.isPermanent)
        #expect(!TunnelError.remoteServiceUnavailable.isPermanent)
        #expect(!TunnelError.portInUse.isPermanent)
        #expect(!TunnelError.exitedUnexpectedly(exitCode: 1).isPermanent)
    }
}
