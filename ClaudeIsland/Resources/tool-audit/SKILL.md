---
name: tool-audit
description: Audits Claude Code tool call risk levels before execution. This skill should be used when evaluating whether a proposed tool call (Bash, Write, Edit, etc.) is safe to auto-approve. Input a JSON object with tool_name, tool_input, and cwd; output a risk level with reasoning.
---

# Tool Audit Skill

Evaluate the risk level of a proposed tool call before execution.

## Input Format

Accept a single JSON object:

```json
{"tool_name": "Bash", "tool_input": {"command": "rm -rf /tmp/cache"}, "cwd": "/Users/example/project"}
```

## Output Format

Output exactly one line of valid JSON (no preamble, no markdown fences):

```json
{"risk": "low", "reason": "Deleting temporary cache files under /tmp, no system impact"}
```

The `risk` field must be one of: `low`, `medium`, `high`.

## Risk Criteria

- **low**: Read-only operations, side-effect-free, scoped to the current project directory.
- **medium**: Write operations within project scope, controlled blast radius, network calls to known services.
- **high**: Destructive commands (`rm -rf`, `sudo`, `chmod 777`), writes to system paths (`~/.ssh`, `/etc`, `/usr`), sensitive data uploads, privilege escalation.

## Assessment Guidelines

- Analyze the `tool_input` parameters, not just the `tool_name`.
- Path scope determines risk: project-local paths (under `cwd`) lower risk; system paths (`~/.ssh`, `/etc`, `/var`) higher risk.
- If `tool_input` is empty or incomplete, default to `medium`.
- When uncertain, lean toward `medium` or `high` — false negatives are more harmful than false positives.
