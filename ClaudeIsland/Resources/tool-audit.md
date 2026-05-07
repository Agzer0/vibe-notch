---
name: tool-audit
description: Audit Claude Code tool call risk. Input tool_name and tool_input, output risk level JSON.
---

# Tool Audit Skill

Audit the risk level of a tool call before execution.

## Input

User provides a JSON object:
```json
{"tool_name": "Bash", "tool_input": {"command": "rm -rf /tmp/cache"}, "cwd": "/Users/example/project"}
```

## Output Format

Output exactly one line of JSON (no extra text):
```json
{"risk": "low", "reason": "Deleting temporary cache files under /tmp, no system impact"}
```

risk must be one of: `low`, `medium`, `high`

## Risk Criteria

- **low**: Read-only operations, no side effects, scoped to current project
- **medium**: Write operations within project scope, controlled blast radius, network calls to known services
- **high**: Destructive commands (rm -rf, sudo, chmod 777), system path writes (~/.ssh, /etc, /usr), sensitive data upload, privilege escalation

## Guidelines

- Analyze tool_input parameters, not just tool_name
- Path scope is critical: project-local paths → lower risk; system paths (~/.ssh, /etc, /var) → higher risk
- If tool_input is empty or incomplete, default to `medium`
- When uncertain, lean toward `medium`/`high` — false negatives are worse than false positives
