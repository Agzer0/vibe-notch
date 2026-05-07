import Foundation
import os.log

private let logger = Logger(subsystem: "com.claudeisland", category: "RiskAssessor")

struct RiskResult: Codable {
    let risk: RiskLevel
    let reason: String

    enum RiskLevel: String, Codable {
        case low, medium, high
    }
}

enum RiskAssessError: Error {
    case timeout
}

actor ToolRiskAssessor {
    static let shared = ToolRiskAssessor()
    private let timeoutSeconds: Double = 15

    private init() {}

    /// Returns nil on failure (caller should degrade to user notification)
    func assess(toolName: String, toolInput: [String: AnyCodable], cwd: String) async -> RiskResult? {
        let inputDict = toolInput.reduce(into: [String: Any]()) { $0[$1.key] = $1.value.value }

        let promptJSON: String
        let prompt: [String: Any] = [
            "tool_name": toolName,
            "tool_input": inputDict,
            "cwd": cwd
        ]
        if let data = try? JSONSerialization.data(withJSONObject: prompt, options: .sortedKeys),
           let str = String(data: data, encoding: .utf8) {
            promptJSON = str
        } else {
            // Ultra-rare fallback — inputDict should always be JSON-serializable
            let escapedTool = toolName.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
            let escapedCwd = cwd.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
            promptJSON = "{\"tool_name\":\"\(escapedTool)\",\"tool_input\":{},\"cwd\":\"\(escapedCwd)\"}"
        }

        let claudePath = findClaudeBinary()
        guard let claudePath else {
            logger.error("Claude binary not found for risk assessment")
            return nil
        }

        do {
            let output = try await withThrowingTaskGroup(of: String.self) { group in
                group.addTask {
                    try await ProcessExecutor.shared.run(
                        claudePath,
                        arguments: ["--skill", "tool-audit", "-p", promptJSON]
                    )
                }
                group.addTask {
                    try await Task.sleep(for: .seconds(self.timeoutSeconds))
                    throw RiskAssessError.timeout
                }
                defer { group.cancelAll() }
                guard let result = try await group.next() else {
                    throw RiskAssessError.timeout
                }
                return result
            }

            // Parse the last non-empty line as JSON (claude may output preamble)
            let lines = output.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            guard let lastLine = lines.last,
                  let data = lastLine.data(using: .utf8),
                  let result = try? JSONDecoder().decode(RiskResult.self, from: data) else {
                logger.warning("Failed to parse risk JSON from output: \(output.prefix(200))")
                return nil
            }

            logger.info("Risk assessed: \(result.risk.rawValue) for \(toolName) — \(result.reason)")
            return result

        } catch {
            logger.warning("Risk assessment failed: \(error.localizedDescription)")
            return nil
        }
    }

    private func findClaudeBinary() -> String? {
        let candidates = [
            "/usr/local/bin/claude",
            "/opt/homebrew/bin/claude",
            NSHomeDirectory() + "/.claude/local/claude",
            NSHomeDirectory() + "/.local/bin/claude",
            "/usr/bin/claude",
        ]
        let fm = FileManager.default
        return candidates.first { fm.fileExists(atPath: $0) }
    }
}
