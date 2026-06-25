import Foundation
import Testing

@testable import SSHTunnelManager

@Suite struct ArgumentsTests {
    @Test func pureForwardUsesDashN() {
        var config = TunnelConfig.makeNew()
        config.sshHost = "bastion.example.org"
        config.localPort = 3000
        config.remoteHost = "127.0.0.1"
        config.remotePort = 3000

        let args = TunnelProcess.arguments(for: config)
        #expect(args.contains("-N"))
        #expect(!args.contains("-tt"))
        #expect(args.contains("-L"))
        #expect(args.contains("127.0.0.1:3000:127.0.0.1:3000"))
        #expect(args.last == "bastion.example.org")
    }

    @Test func remoteCommandForcesPTYAndAppendsCommand() {
        var config = TunnelConfig.makeNew()
        config.sshHost = "bastion.example.org"
        config.remoteCommand = "kubectl port-forward service/example 3000:80"

        let args = TunnelProcess.arguments(for: config)
        // -tt forces a PTY so the remote command receives SIGHUP when the tunnel drops.
        #expect(args.contains("-tt"))
        #expect(!args.contains("-N"))
        // The command is passed as a single trailing argument, after the ssh host.
        #expect(args.last == "kubectl port-forward service/example 3000:80")
        let hostIndex = args.firstIndex(of: "bastion.example.org")
        #expect(hostIndex != nil && hostIndex! < args.count - 1)
    }

    @Test func blankRemoteCommandIsTreatedAsPureForward() {
        var config = TunnelConfig.makeNew()
        config.remoteCommand = "   "

        let args = TunnelProcess.arguments(for: config)
        #expect(args.contains("-N"))
        #expect(!args.contains("-tt"))
    }
}
