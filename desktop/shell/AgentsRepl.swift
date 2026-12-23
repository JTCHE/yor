#if !canImport(Darwin)
import CraCore
import Foundation

// browser_repl (MCPServer+Repl.swift) runs an agent's script in a program made with JavaScriptCore, which only the Mac has. Here
// the tool is off, as it is there until the person turns it on, and no setting offers it: what the server asks of its runs is nothing.
final class ActiveReplRun {}

extension MCPServer {
    func hasActiveReplRun(for owner: UUID) -> Bool { false }
    func handleHeaderAbortForRepl(owners: Set<UUID>?) {}
    func revokeReplPermissions(reason: String) {}
    func cancelReplRuns(forClient clientID: Int32) {}
    func cancelReplRuns(forOwner owner: UUID, clearState: Bool, reason: String) {}
    func cancelAllReplRuns(clearAllState: Bool, reason: String) {}
    func runRepl(_ arguments: [String: Any], owner: UUID, agentName: String?, clientID: Int32, reply: MCPReply?, finishOnEOF: (() -> Void)?,
                 canContinue: @escaping () -> Bool, completion: @escaping ([String: Any]) -> Void) {
        completion(MCPError.content("browser_repl isn't available on this system.", code: .toolDisabled))
    }
}
#endif
