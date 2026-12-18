---
name: claude-project-dir-only-in-hook-env
description: CLAUDE_PROJECT_DIR is set in a hook's process environment, not in Bash tool calls; an empty echo proves nothing, so check a hook through its spec
metadata:
  type: reference
---

`echo $CLAUDE_PROJECT_DIR` in a Bash tool call prints an empty line, and that is normal: Claude Code sets the variable for hook processes only (spec 095, confirmed by the coordinator, 2026-12-17). A hook that needs the project folder must work from it or from its own path; to see how it behaves, run its spec (`spec/claude/`), which sets the variable itself.

Related: [[hooks-need-repo-project-dir]].
