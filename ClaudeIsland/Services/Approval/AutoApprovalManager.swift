import Foundation
import os.log

private let logger = Logger(subsystem: "com.claudeisland", category: "AutoApproval")

enum ApprovalDecision {
    case allow(reason: String)
    case ask
}

actor AutoApprovalManager {
    static let shared = AutoApprovalManager()

    private init() {}

    /// Evaluate a PermissionRequest event against allowlist/blocklist rules
    /// and optional sub-agent risk assessment.
    ///
    /// Decision flow:
    /// 1. Blocklist match       → .ask + optional notification
    /// 2. Allowlist match       → .allow (silent)
    /// 3. Sub-agent .low        → .allow (silent)
    /// 4. Sub-agent medium/high → .ask + optional notification
    /// 5. Sub-agent failure     → .ask (degradation)
    ///
    /// - Parameter event: The hook event to evaluate.
    /// - Returns: `.allow` for auto-approval, `.ask` to show the permission UI.
    func evaluate(_ event: HookEvent) async -> ApprovalDecision {
        guard AppSettings.autoApproveEnabled else {
            logger.debug("Auto-approval disabled, defaulting to ask")
            return .ask
        }

        let toolName = event.tool ?? "unknown"
        let toolInputJSON = serializeToolInput(event.toolInput)
        let cwd = event.cwd

        // 1. Check blocklist
        let blocklist = AppSettings.permissionRules.filter { $0.action == .blocklist }
        if matchRule(list: blocklist, toolName: toolName, inputJSON: toolInputJSON) {
            logger.info("Blocklist match for \(toolName) — asking user")
            notifyIfEnabled(toolName: toolName, risk: "high", reason: "Blocked by rules")
            return .ask
        }

        // 2. Check allowlist
        let allowlist = AppSettings.permissionRules.filter { $0.action == .allowlist }
        if matchRule(list: allowlist, toolName: toolName, inputJSON: toolInputJSON) {
            logger.info("Allowlist match for \(toolName) — auto-approving")
            return .allow(reason: "Allowlist match for \(toolName)")
        }

        // 3. Gray area — sub-agent assessment
        logger.info("Gray area for \(toolName) — invoking sub-agent")
        if let result = await ToolRiskAssessor.shared.assess(
            toolName: toolName,
            toolInput: event.toolInput ?? [:],
            cwd: cwd
        ) {
            if result.risk == .low {
                logger.info("Sub-agent assessed low risk for \(toolName) — auto-approving")
                return .allow(reason: "Sub-agent: \(result.reason)")
            } else {
                logger.info("Sub-agent assessed \(result.risk.rawValue) risk for \(toolName) — asking user")
                notifyIfEnabled(toolName: toolName, risk: result.risk.rawValue, reason: result.reason)
                return .ask
            }
        }

        // 4. Degradation — sub-agent failed
        logger.warning("Sub-agent assessment failed for \(toolName) — degrading to user")
        notifyIfEnabled(toolName: toolName, risk: "unknown", reason: "Risk assessment unavailable")
        return .ask
    }

    // MARK: - Private

    private func matchRule(list: [ToolPermissionRule], toolName: String, inputJSON: String) -> Bool {
        for rule in list {
            guard rule.toolName == toolName else { continue }
            guard let pattern = rule.parameterPattern else { return true }
            guard let regex = try? NSRegularExpression(pattern: pattern) else {
                logger.warning("Skipping rule for \(rule.toolName) — invalid regex pattern: \(pattern)")
                continue
            }
            let range = NSRange(inputJSON.startIndex..., in: inputJSON)
            if regex.firstMatch(in: inputJSON, range: range) != nil {
                return true
            }
        }
        return false
    }

    private func serializeToolInput(_ input: [String: AnyCodable]?) -> String {
        guard let input else { return "{}" }
        let dict = input.reduce(into: [String: Any]()) { $0[$1.key] = $1.value.value }
        if let data = try? JSONSerialization.data(withJSONObject: dict, options: .sortedKeys),
           let str = String(data: data, encoding: .utf8) {
            return str
        }
        return "{}"
    }

    private func notifyIfEnabled(toolName: String, risk: String, reason: String) {
        guard AppSettings.notifyOnPermission else { return }
        NotificationManager.shared.send(
            title: "Claude wants to run \(toolName)",
            body: "[\(risk)] \(reason)"
        )
    }
}
