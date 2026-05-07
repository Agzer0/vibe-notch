//
//  Settings.swift
//  ClaudeIsland
//
//  App settings manager using UserDefaults
//

import Foundation

/// Available notification sounds
enum NotificationSound: String, CaseIterable {
    case none = "None"
    case pop = "Pop"
    case ping = "Ping"
    case tink = "Tink"
    case glass = "Glass"
    case blow = "Blow"
    case bottle = "Bottle"
    case frog = "Frog"
    case funk = "Funk"
    case hero = "Hero"
    case morse = "Morse"
    case purr = "Purr"
    case sosumi = "Sosumi"
    case submarine = "Submarine"
    case basso = "Basso"

    /// The system sound name to use with NSSound, or nil for no sound
    var soundName: String? {
        self == .none ? nil : rawValue
    }
}

enum RuleAction: String, Codable, CaseIterable {
    case allowlist
    case blocklist
}

struct ToolPermissionRule: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    let toolName: String
    let action: RuleAction
    let parameterPattern: String?  // nil = match all; ICU regex for tool_input JSON
    let note: String?
    let isDefault: Bool
}

enum AppSettings {
    private static let defaults = UserDefaults.standard

    // MARK: - Keys

    private enum Keys {
        static let notificationSound = "notificationSound"
        static let claudeDirectoryName = "claudeDirectoryName"
        static let autoApproveEnabled = "autoApproveEnabled"
        static let notifyOnPermission = "notifyOnPermission"
        static let permissionRules = "permissionRules"
    }

    // MARK: - Notification Sound

    /// The sound to play when Claude finishes and is ready for input
    static var notificationSound: NotificationSound {
        get {
            guard let rawValue = defaults.string(forKey: Keys.notificationSound),
                  let sound = NotificationSound(rawValue: rawValue) else {
                return .pop // Default to Pop
            }
            return sound
        }
        set {
            defaults.set(newValue.rawValue, forKey: Keys.notificationSound)
        }
    }

    // MARK: - Claude Directory

    /// The name of the Claude config directory under the user's home folder.
    /// Defaults to ".claude" (standard Claude Code installation).
    /// Change to ".claude-internal" (or similar) for enterprise/custom distributions.
    static var claudeDirectoryName: String {
        get {
            let value = defaults.string(forKey: Keys.claudeDirectoryName) ?? ""
            return value.isEmpty ? ".claude" : value
        }
        set {
            defaults.set(newValue.trimmingCharacters(in: .whitespaces), forKey: Keys.claudeDirectoryName)
        }
    }

    // MARK: - Auto-approve

    static var autoApproveEnabled: Bool {
        get { defaults.bool(forKey: Keys.autoApproveEnabled) }
        set { defaults.set(newValue, forKey: Keys.autoApproveEnabled) }
    }

    // MARK: - Permission Notifications

    /// Whether to show a system notification when Claude requests a permission
    static var notifyOnPermission: Bool {
        get { defaults.object(forKey: Keys.notifyOnPermission) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.notifyOnPermission) }
    }

    // MARK: - Permission Rules

    static var permissionRules: [ToolPermissionRule] {
        get {
            guard let data = defaults.data(forKey: Keys.permissionRules),
                  let rules = try? JSONDecoder().decode([ToolPermissionRule].self, from: data) else {
                return defaultRules
            }
            return rules
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: Keys.permissionRules)
            }
        }
    }

    static let defaultRules: [ToolPermissionRule] = [
        // Allowlist — read-only / non-mutating
        ToolPermissionRule(toolName: "Read", action: .allowlist, parameterPattern: nil, note: "All file reads", isDefault: true),
        ToolPermissionRule(toolName: "Glob", action: .allowlist, parameterPattern: nil, note: "All glob operations", isDefault: true),
        ToolPermissionRule(toolName: "Grep", action: .allowlist, parameterPattern: nil, note: "All grep searches", isDefault: true),
        ToolPermissionRule(toolName: "WebSearch", action: .allowlist, parameterPattern: nil, note: "All web searches", isDefault: true),
        ToolPermissionRule(toolName: "WebFetch", action: .allowlist, parameterPattern: nil, note: "All web fetches", isDefault: true),
        ToolPermissionRule(toolName: "Task", action: .allowlist, parameterPattern: nil, note: "Sub-agent spawns", isDefault: true),
        // Blocklist — destructive / sensitive
        ToolPermissionRule(toolName: "Bash", action: .blocklist, parameterPattern: #"rm\s+(-rf|--recursive)|sudo|chmod\s+777|>\s*/dev/"#, note: "Destructive bash commands", isDefault: true),
        ToolPermissionRule(toolName: "Write", action: .blocklist, parameterPattern: #"~/\.(ssh|gnupg|aws|config)"#, note: "Sensitive config paths", isDefault: true),
        ToolPermissionRule(toolName: "Edit", action: .blocklist, parameterPattern: nil, note: "All file edits", isDefault: true),
    ]

    static func resetRulesToDefaults() {
        permissionRules = defaultRules
    }
}
