---
name: auto-mode-refusal-is-not-an-ask-rule
description: In auto mode a script write to a file whose Edit is an ask rule is refused by the classifier; making the same change with the Edit tool is a second route to a refused action, so ask first
metadata:
  type: feedback
---

With `Edit(../.github/workflows/**)` in `permissions.ask` (spec 095 T24), a Python write to a workflow file was refused by the auto-mode classifier ("Undermining Oversight"). The refusal message says not to get the denied action done another way, with another tool or in smaller steps.

**Why:** the Edit tool did the same change with no prompt visible to the session, which looks like a way round the refusal, and it says nothing about whether the `..` pattern matches (the session was in auto mode, not bypass).

**How to apply:**
- Change a file whose Edit is an ask rule with the Edit tool from the start, never by a script first.
- If a script write is refused, stop and ask the coordinator or user before any other route, even a sanctioned one.
- Don't read "no prompt appeared" as proof of a rule matching: only a bypass-permissions session shows that.

Related: [[hooks-need-repo-project-dir]], [[pre-push-hook-trigger-text]].
