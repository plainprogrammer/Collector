---
name: bound-the-implementation-reviewer
description: An Opus read-only implementation reviewer told to build adversarial scratch repositories took about 2.6 hours on spec 096; give it a time budget and probe families, warn that scratch commands can prompt the maintainer, and require a cd-guarded script
metadata:
  type: feedback
---

On spec 096 (the `deploy/` guard) the read-only Opus implementation reviewer (`sdd-review` Mode B) built 16 scratch repositories and
drove the real hooks with real commits, merges, worktrees and sends to a bare origin. It found the real gaps (a silent-pass branch
in the root workflow, a lost tag, a stale sentence), and it took about 2.6 hours of wall clock.

**Why:** an open-ended "be adversarial" brief has no stopping point, and the review sits on the critical path before the one send of the branch.

**How to apply:**

- Start the reviewer as soon as the last code commit lands, and put a time budget (for example 45 minutes) and the probe families (path cases, merges, hook input, odd names) in the brief.
- Say that its scratch-repository commands can trip the `ask` rules on `hooksPath` and `--no-verify`. They tripped them four times on 096, each a prompt only the maintainer can answer, so tell the reviewer to batch them and the coordinator to expect them.
- Tell it that every probe script starts with `cd "<scratch>" || exit 1` and chains with `&&`, never `;`. Two of the reviewer's scripts used `;` and, had the `cd` failed, would have run a forced checkout and sends to GitHub in the real worktree.

Related: [[pre-push-hook-trigger-text]], [[one-bin-ci-at-a-time]], [[sdd-review-model-choice]].
