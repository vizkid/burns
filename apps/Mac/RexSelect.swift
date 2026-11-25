import AppKit
import BurnsKit

/// Focuses a pane on its Rex server and selects its session and window in this Mac's Rex app.
enum PaneFocus {
    private static let rexBundleID = "com.superlogical.rex"

    /// Returns an error message when Rex could not select the pane, or nil on success.
    @MainActor
    static func select(_ pane: PaneShare) async -> String? {
        var place = RexHosts.place(host: pane.server, here: RexHosts.thisMachine, rex: Rex.cachedHosts)
        if case .unreachable = place {
            place = RexHosts.place(host: pane.server, here: RexHosts.thisMachine, rex: await Rex.hosts())
        }
        let server: [String]
        switch place {
        case .here: server = []
        case .server(let name): server = ["-S", name]
        case .unreachable(let why): return "\(pane.host): \(why)"
        }

        async let focused = Rex.run(RexSelect.focusArgs(server: server, session: pane.session, block: pane.block), limit: 5)
        async let inspected = Rex.json(RexBlockInspect.self, RexSelect.inspectArgs(server: server, session: pane.session, block: pane.block))
        async let clients = Rex.json(RexClients.self, RexSelect.clientsArgs(server: server))

        if case .failure(let f) = await focused {
            return f.text.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        let app = NSRunningApplication.runningApplications(withBundleIdentifier: rexBundleID).first
        guard let inspected = await inspected else {
            app?.activate()
            return "Could not inspect pane on \(pane.host)."
        }
        guard let client = await clients?.client(for: RexHosts.thisMachine, local: place == .here) else {
            return app == nil ? "Rex is not running." : "Rex is not connected to \(pane.host)."
        }

        let selected = await Rex.run(
            RexSelect.selectArgs(server: server, client: client, sessionID: inspected.sessionID, windowID: inspected.block.windowID),
            limit: 5
        )
        if case .failure(let f) = selected {
            return f.text.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        app?.activate()
        return nil
    }
}
