import Foundation

/// `rex client ls --json`: finds this Mac's connected Rex app client on a server.
public struct RexClients: Decodable, Equatable, Sendable {
    public struct Client: Decodable, Equatable, Sendable {
        public struct Info: Decodable, Equatable, Sendable {
            public var kind: String?
            public var label: String?
            public init(kind: String? = nil, label: String? = nil) { self.kind = kind; self.label = label }
        }

        public struct Principal: Decodable, Equatable, Sendable {
            public var transport: String?
            public var node: String?
            public init(transport: String? = nil, node: String? = nil) { self.transport = transport; self.node = node }
        }

        public var id: String
        public var state: String?
        public var info: Info?
        public var principal: Principal?

        private enum CodingKeys: String, CodingKey {
            case id = "client_id", state = "connection_state", info, principal
        }

        public init(id: String, state: String? = "connected", info: Info? = nil, principal: Principal? = nil) {
            self.id = id; self.state = state; self.info = info; self.principal = principal
        }
    }

    public var clients: [Client]
    public init(clients: [Client]) { self.clients = clients }

    /// The connected Rex app client for `machine`. On a local server a unix-socket app client is
    /// this Mac; on a remote server the client matches by Tailscale node or app label, so selecting
    /// a pane never hijacks another Mac's Rex window.
    public func client(for machine: String, local: Bool) -> String? {
        let apps = clients.filter { $0.info?.kind == "app" && ($0.state == nil || $0.state == "connected") }
        let me = RexHosts.short(machine)
        if local {
            let unix = apps.filter { $0.principal?.transport == "unix" }
            if let match = unix.first(where: { $0.info?.label.map(RexHosts.short) == me }) { return match.id }
            if let first = unix.first { return first.id }
        } else if let match = apps.first(where: { $0.principal?.node.map(RexHosts.short) == me }) {
            return match.id
        }
        return apps.first(where: { $0.info?.label.map(RexHosts.short) == me })?.id
    }
}

/// `rex block inspect -s <session> <block> --json`: the server-assigned session and window IDs
/// that `session.select` needs.
public struct RexBlockInspect: Decodable, Equatable, Sendable {
    public struct Block: Decodable, Equatable, Sendable {
        public var windowID: String?
        private enum CodingKeys: String, CodingKey { case windowID = "window_id" }
        public init(windowID: String? = nil) { self.windowID = windowID }
    }

    public var sessionID: String
    public var block: Block

    private enum CodingKeys: String, CodingKey { case sessionID = "session_id", block }

    public init(sessionID: String, block: Block) { self.sessionID = sessionID; self.block = block }
}

/// CLI arguments for focusing a pane on its server and selecting its session in Rex.
public enum RexSelect {
    public static func focusArgs(server: [String], session: String, block: String) -> [String] {
        server + ["focus", "-s", session, block]
    }

    public static func inspectArgs(server: [String], session: String, block: String) -> [String] {
        server + ["block", "inspect", "-s", session, block, "--json"]
    }

    public static func clientsArgs(server: [String]) -> [String] {
        server + ["client", "ls", "--json"]
    }

    public static func selectArgs(server: [String], client: String, sessionID: String, windowID: String?) -> [String] {
        var args = server + ["-C", client, "do", "session.select", "session_id=\(sessionID)"]
        if let windowID, !windowID.isEmpty { args.append("window_id=\(windowID)") }
        return args
    }
}
