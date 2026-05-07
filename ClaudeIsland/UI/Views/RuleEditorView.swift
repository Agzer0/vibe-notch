import SwiftUI

struct RuleEditorView: View {
    @State private var rules: [ToolPermissionRule]
    @Environment(\.dismiss) private var dismiss
    @State private var showAddSheet = false

    init() {
        _rules = State(initialValue: AppSettings.permissionRules)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Permission Rules").font(.headline)
                Spacer()
                Button("Reset to Default") {
                    AppSettings.resetRulesToDefaults()
                    rules = AppSettings.permissionRules
                }
                Button("Done") {
                    AppSettings.permissionRules = rules
                    dismiss()
                }
            }

            ScrollView {
                ForEach(rules) { rule in
                    HStack(spacing: 8) {
                        Circle()
                            .fill(rule.action == .allowlist ? Color.green : Color.red)
                            .frame(width: 8, height: 8)
                        Text(rule.toolName)
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                        Text(rule.action == .allowlist ? "Allow" : "Block")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        if let pattern = rule.parameterPattern {
                            Text("pattern: \(pattern)")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        if !rule.isDefault {
                            Button {
                                rules.removeAll { $0.id == rule.id }
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 10))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                }
            }

            Button("Add Rule") {
                showAddSheet = true
            }
        }
        .padding()
        .frame(width: 500, height: 400)
        .onDisappear {
            AppSettings.permissionRules = rules
        }
        .sheet(isPresented: $showAddSheet) {
            AddRuleView { newRule in
                rules.append(newRule)
            }
        }
    }
}

struct AddRuleView: View {
    @State private var toolName = ""
    @State private var action: RuleAction = .allowlist
    @State private var pattern = ""
    @State private var note = ""
    @Environment(\.dismiss) private var dismiss
    let onAdd: (ToolPermissionRule) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Add Rule").font(.headline)

            TextField("Tool name (e.g. Bash)", text: $toolName)
                .textFieldStyle(.roundedBorder)

            Picker("Action", selection: $action) {
                Text("Allow").tag(RuleAction.allowlist)
                Text("Block").tag(RuleAction.blocklist)
            }

            TextField("Parameter pattern (regex, optional)", text: $pattern)
                .textFieldStyle(.roundedBorder)

            TextField("Note (optional)", text: $note)
                .textFieldStyle(.roundedBorder)

            HStack {
                Button("Cancel") { dismiss() }
                Spacer()
                Button("Add") {
                    let rule = ToolPermissionRule(
                        toolName: toolName.trimmingCharacters(in: .whitespaces),
                        action: action,
                        parameterPattern: pattern.isEmpty ? nil : pattern,
                        note: note.isEmpty ? nil : note,
                        isDefault: false
                    )
                    onAdd(rule)
                    dismiss()
                }
                .disabled(toolName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding()
        .frame(width: 400, height: 280)
    }
}
