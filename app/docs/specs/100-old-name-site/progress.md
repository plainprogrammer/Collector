# SDD progress — spec: docs/specs/100-old-name-site/
Phase: specify — started — 2026-12-18
Ruling: Gate A taken by the worker, both recommendations (read all of site/ with no exclusion; run the check from a step in site.yml) — the coordinator stopped without answering and said to decide — a different ruling is a PATCH
Phase: specify — complete — 2026-12-18
Phase: execute — started — 2026-12-18
Ruling: bounded route, no plan.md — execution began before the coordinator's Gate A reply (the worker had taken the recommendations when told to decide) and the Opus implementation review stands in for the plan review — accepted by the coordinator, 2026-12-18
Ruling: spec PATCH v1.0.1: AC-3.6 names the old name in site/AGENTS.md without spelling its forms — the check reads that file and would fail on them — accepted by the coordinator
Task AC-1.1..AC-1.7: complete — commits 15b5a784..15b5a784 — tests: 12 new examples seen failing first, spec/script/old_name 69 examples 0 failures
Task AC-3.1..AC-3.6: complete — commits b00375ba..053f4efa — tests: read, bin/ci checks green
Task AC-2.1..AC-2.2: complete — commits a3ef1687..a3ef1687 — tests: workflow YAML parsed, 170 examples 0 failures in image_publishing, advisory_response and push_scope specs
Phase: execute — complete — 2026-12-18
Ruling: spec PATCH v1.0.2: AC-2.3's GitHub probe is replaced by the local failing run and the Site step's green run — the pre-push hook blocks the probe commit by design and a bypass is the maintainer's — the coordinator stopped without answering, the worker chose this; the maintainer may still run the probe with --no-verify (the local branch is kept)
