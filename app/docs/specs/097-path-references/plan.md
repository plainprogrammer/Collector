# Implementation Plan: Documents and Agent Memory Point at Real Paths After the Move

**Goal:** A one-time script finds, and fixes, every path reference the #480 move broke in the swept documents; the rules it applied are written down and its last report shows zero left.
**Spec:** docs/specs/097-path-references/spec.md (v0.3.0, approved at Gate A on 2026-12-18)
**Decisions:** none (no ADR); spec 095 decisions 11, 13 and 14 say what #480 already fixed.
**Created:** 2026-12-18

The spec has decisions (D1 to D7) and acceptance criteria and no numbered functional requirements, so a task says `Implements: D…` and `Satisfies: AC-…`. Everything runs from `app/` (the session's folder); the repository root is its parent.

## Global Constraints

- Standard library only; no gem (spec decision 6). The script lives in `script/path_references/`, is **not** a `bin/ci` step, and `config/ci.rb` is not edited (AC-3.5).
- The script never opens `.kamal/secrets`, `config/master.key`, a `.env*` file, anything under `storage/` or anything under `deploy/` (AC-1.12). It reads only the tracked `.md` files of D1 and `.git-blame-ignore-revs`, and learns other paths from `git ls-files` and `git ls-tree`. Every `git grep` an agent runs from the root ends with `':!app/.kamal/secrets'`.
- Changes to documents are paths only: no decision, sentence or typo is touched (spec, Out of Scope). A mechanical commit holds no hand edit (AC-3.4).
- Each mechanical commit's message gives the folder or form and the count changed. Commits are Conventional (`docs(specs): …`, `docs(adr): …`, `chore(script): …`) and end with the attribution line the session's reminder gives. One git operation per shell call; a command or commit message that holds "git" and then "push", or mentions the hook, goes through a file and `-F`. Once pushed, `main` comes in by merge, never rebase; never force; never `git stash`, `git reset` or `git checkout` on files.
- One full `bin/ci` at a time across all worktrees: ask the coordinator for a slot before a full run or a push, and say "slot released" with the SHA and result afterwards. Targeted spec runs need none. No test run while another run uses this worktree's test database (subagents share it).
- Suite command for the script's own examples: `bin/rspec spec/script/path_references` (expected: 0 failures). The gate: `bin/ci checks` passes (RuboCop, YARD, the comment ratchet, Brakeman, licences, the old-name check, which reads `CLAUDE.md` and `.claude/`).
- Code documentation: header comment on each script file saying why the rule is what it is (spec Contracts), `@param`/`@return` on public methods as `script/old_name/check.rb` does. A spec for the rule lives in `spec/script/path_references/` and uses `GitSandbox` (`spec/support/git_sandbox.rb`), tagged `:git_sandbox`, `type: :model`.
- Old-name check: none of the old application name's forms in `.claude/` or `CLAUDE.md` edits (`ruby script/old_name/check.rb`).

## Review Focus

1. **A `moved` verdict that rewrites a pinned token.** One line can hold `git show <sha>^:old/path` and a live link to the same path; the rewrite replaces by column. Pinned in T5: test case "rewrites only the moved token on a line that also holds a pinned pointer".
2. **A verdict that hides a broken reference.** `KEPT` is consulted only for tokens that would be `moved`, `moved, with a line`, `gone` or `ambiguous`, and an entry with the wrong count is stale. Pinned in T3: test case "reports a stale entry when its count is wrong".
3. **The root-document ambiguity.** After #481 a bare `README.md` in a root document resolves to a different file than it meant. Pinned in T2: test case "ambiguous: a bare name that now exists at the root and under app/".
4. **Reading what must not be read.** Pinned in T4: test case "opens no file outside the swept documents and the blame-ignore file".
5. **Rewriting the wrong frame.** Bare paths in app documents are app-relative; a root file takes `../`; a root document's moved path takes `app/`. Pinned in T5: test case "writes each bare path in its document's own frame".

## Wave 0: Contracts and Stubs

### Task T0: Contract tests and stubs

**Implements:** D2, D3, D4, D5 | **Satisfies:** AC-1.1, AC-1.3, AC-1.4 (the contract; T1 to T5 fill it in)
**Files:** Create `script/path_references/check.rb`, `spec/script/path_references/check_spec.rb`, `spec/support/path_references_sandbox.rb`
**Interfaces:**
- Consumes: `GitSandbox#git!(dir, *args)` (it clears `GIT_DIR`, `GIT_WORK_TREE` and `GIT_INDEX_FILE`).
- Produces (stubs raising `NotImplementedError`, signatures fixed here):
  - `PathReferences::Reference = Data.define(:file, :line, :column, :form, :token, :rev, :path, :suffix, :fragment)`: `file` is repository-relative (every path in the script is); `form` is `:link`, `:path` or `:address`; `token` the exact text to replace, `column` its 0-based offset in the line; `rev` the revision prefix split off a pointer (`0123abc^`, `v0.2.1`, `HEAD`, `origin/main`) or nil, and for an address the ref after `blob/` or `tree/`; `path` the path part, `suffix` a `:N` or `:N-M` or nil, `fragment` a `#…` or nil.
  - `PathReferences::Finding = Data.define(:reference, :verdict, :place)`: `verdict` is `:ok`, `:pinned`, `:pattern`, `:exempt`, `:kept`, `:history`, `:moved`, `:moved_with_line`, `:gone` or `:ambiguous`; `place` the current place for a moved one, else nil.
  - `PathReferences::Result = Data.define(:findings, :stale_kept, :outside_sweep, :would_be_moved)` (`outside_sweep` and `would_be_moved` are arrays of `Finding`) with `#counts` (`Hash{Symbol => Integer}`) and `#exit_status` (`0`, or `1` when any of `:moved`, `:moved_with_line`, `:gone`, `:ambiguous` or a stale `KEPT` entry is above 0).
  - `PathReferences::Check.new(repository_root, reader: File.method(:read), exempt: EXEMPT, kept: KEPT)`; `#call` returns a `Result`.
  - `PathReferences::Rewrite.new(check)`; `#call(only: [], form: nil)` returns the number of tokens changed.
  - `PathReferences.main(argv, out: $stdout, root: nil, exempt: EXEMPT, kept: KEPT)` returns the exit status (`root` nil means `git rev-parse --show-toplevel`; the examples pass the sandbox and an empty `kept`, so a filled `KEPT` can't make them report stale entries).
  - Sandbox helper `PathReferencesSandbox#build_move_sandbox(dir, before:, stay: DEFAULT_STAY, after_files: {}, remove: [])` (a summary comment on the module and method, since the comment ratchet judges `spec/support/`): commits `before` (a Hash of path to text) as the old layout, always including a filler file `app-filler.txt` so the move commit is never empty; makes the move commit with `git mv` of everything under an `app/` folder except the paths starting with an entry of `stay` (default `%w[docs/north-star.md docs/roadmap.md orca.yaml .github/]`); writes the root `.git-blame-ignore-revs` with the move commit's SHA; then, in a later commit, writes `after_files` and deletes `remove` (so `app.yml`, a new root `README.md`, or a deleted file are tracked as the example needs); returns `dir`.

**Test cases:**
- `reports a moved link` — Given a sandbox where root `docs/roadmap.md` links `specs/001-x/spec.md`, which the move put under `app/docs/specs/001-x/spec.md`, when `Check#call` runs, then one finding is `:moved` with place `app/docs/specs/001-x/spec.md` and `exit_status` is 1.
- `counts a never-existing path as history` — Given a link to `specs/009-never/spec.md` that no tree held, then the finding is `:history` and `exit_status` is 0.
- `leaves a pinned pointer` — Given a code span `git show 0123abc^:docs/specs/001-x/plan.md` whose path exists nowhere now, then the finding is `:pinned`. (This needs the `rev` split of T1, so its stub fails now.)

**Depends on:** nothing
**Wave:** 0

```ruby
# spec/script/path_references/check_spec.rb (the contract; T1 to T5 add the rest of the criteria)
require "rails_helper"
require "tmpdir"
require Rails.root.join("script/path_references/check").to_s

RSpec.describe PathReferences::Check, :git_sandbox, type: :model do # rubocop:disable RSpec/SpecFilePathFormat -- the file is script/path_references/check.rb
  include PathReferencesSandbox

  let(:dir) { Dir.mktmpdir }

  after { FileUtils.remove_entry(dir) }

  def verdicts(before:, after_files: {})
    build_move_sandbox(dir, before:, after_files:)
    described_class.new(dir).call.findings.map(&:verdict)
  end

  it "reports a moved link", :aggregate_failures do
    build_move_sandbox(dir, before: {
      "docs/roadmap.md" => "[spec](specs/001-x/spec.md)\n", "docs/specs/001-x/spec.md" => "# x\n"
    })
    result = described_class.new(dir).call
    expect(result.findings.map(&:verdict)).to eq([:moved])
    expect(result.findings.first.place).to eq("app/docs/specs/001-x/spec.md")
    expect(result.exit_status).to eq(1)
  end

  it "counts a never-existing path as history" do
    expect(verdicts(before: {"docs/roadmap.md" => "[x](specs/009-never/spec.md)\n"})).to eq([:history])
  end

  it "leaves a pinned pointer" do
    expect(verdicts(before: {"docs/roadmap.md" => "`git show 0123abc^:docs/specs/001-x/plan.md`\n"})).to eq([:pinned])
  end
end
```

Stubs raise `NotImplementedError`. Run `bin/rspec spec/script/path_references` and confirm the contract tests FAIL, and run `bin/rubocop -a` on the new files (the snippet is a sketch: omakase spacing is `{a: 1}` and `[:moved]`, no space inside braces or brackets). Commit: `test(097): add the path-reference contract tests and stubs`.

## Wave 1: The script

Native, one task after another: every task edits the script's files, so no two share a wave. Each task writes its examples first (red), then the code (green), and commits.

### Task T1: Tokenizer (extraction)

**Implements:** D2 | **Satisfies:** AC-1.10, AC-1.13 (the first two clauses)
**Files:** Create `script/path_references/tokenizer.rb`, `spec/script/path_references/tokenizer_spec.rb`; Modify `script/path_references/check.rb` (require it).
**Interfaces:**
- Consumes: `PathReferences::Reference` (T0).
- Produces: `PathReferences::Tokenizer.call(file, text, top_level:, renamed_basenames:) -> Array<Reference>`. A `<rev>:` or `<rev>^:` prefix (a 7 to 40 hex SHA, `v\d…`, `HEAD`, `origin/<branch>`) is split off into `rev` **before** the top-level-name test, so `0123abc^:docs/x.md` and `origin/main:docs/x.md` give a reference whose path is `docs/x.md`. `top_level` is the `Set<String>` of first-level names of the tree before the move (read by `Layout`, T2); `renamed_basenames` is `{"ci.yml" => ".github/workflows/ci.yml"}`. It finds links (not schemes other than the GitHub `blob`/`tree` form, not anchors alone, not `mailto:`), code-span and code-block tokens (split on whitespace, quotes, parentheses, brackets, backticks; trailing `.`, `,`, `;` removed; `:N`/`:N-M` kept apart), and GitHub addresses.
- A `pattern?` predicate: `PathReferences::Tokenizer.pattern?(token) -> Boolean` (true for `*`, `<`, `{`, `NNN`, `…`, `...`, `$`).

**Test cases:**
- `finds a link target and its fragment` — Given `[a](../x.md#h)`, then one `:link` reference with path `../x.md`, fragment `#h`, and `column` pointing at the target text.
- `skips schemes, anchors and mailto` — Given `[a](https://example.com/x)`, `[b](#top)`, `[c](mailto:a@b.c)`, then none.
- `finds a path in a code span and in a block` — Given `` `bin/ci` `` and a fenced line `cp orca.yaml x`, then both are `:path`.
- `keeps a line suffix apart` — Given `` `ci.yml:136-140` ``, then path `ci.yml`, suffix `:136-140`.
- `ignores a leading slash` — Given `` `/.github` `` and `` `/rails/LICENSE` ``, then none (AC-1.13).
- `finds only blob and tree addresses` — Given `https://github.com/plainprogrammer/wyrmshoard/blob/main/docs/x.md` and `…/issues/482`, then one `:address`.
- `marks a pattern` — Given `docs/specs/NNN-*/plan.md`, `<sha>`, `a{b,c}`, then `pattern?` is true for each (AC-1.10).
- `splits a revision prefix off a pointer` — Given `` `git show 0123abc^:docs/x.md` ``, `` `v0.2.1:db/schema.rb` ``, `` `HEAD:docs/x.md` `` and `` `origin/main:docs/x.md` ``, then four `:path` references with `rev` `0123abc^`, `v0.2.1`, `HEAD`, `origin/main` and the path after the colon.
- `reads a tag address as pinned input` — Given `…/blob/v0.3.0/docs/x.md`, then one `:address` with `rev` `v0.3.0` (AC-1.13).
- `needs a top-level name or a root file` — Given `` `models/lot.rb` `` (first segment not a top-level name), then none.

**Depends on:** Wave 0
**Wave:** 1

### Task T2: Layout and the verdict rules

**Implements:** D3, D4 steps 1 to 3 and 6 to 7 | **Satisfies:** AC-1.1 to AC-1.9, AC-1.17
**Files:** Create `script/path_references/layout.rb`, `script/path_references/verdict.rb`, `spec/script/path_references/verdict_spec.rb`; Modify `script/path_references/check.rb`.
**Interfaces:**
- Consumes: `Tokenizer.call` (T1).
- Produces: `PathReferences::Layout.new(repository_root, move_sha)` with `#top_level -> Set<String>`, `#tracked?(path) -> Boolean` (a tracked file, or a folder that holds one), `#existed_before?(path) -> Boolean`, `#current_place(p0) -> String?` (`app/`+p0 if tracked, else p0 if tracked, else the rename table `{".github/workflows/ci.yml" => ".github/workflows/app.yml"}`), and `Layout.move_sha(repository_root, reader) -> String` (every git call the class makes clears `GIT_DIR`, `GIT_WORK_TREE` and `GIT_INDEX_FILE`, as `GitSandbox` does, so a run under a hook reads the right repository) (first non-comment line of `.git-blame-ignore-revs`; raises `PathReferences::NoMoveCommit` with a message when the file or the commit is missing).
- `PathReferences::Verdict.new(layout)`; `#call(reference) -> Finding` applying steps 1 (pinned: `<rev>:` or `<rev>^:` with a 7 to 40 hex SHA, a `v\d` tag, `HEAD` or `origin/<branch>`; or an address whose ref isn't `main`), 2 (pattern), 3 (ok; and ambiguous for a bare path in a root document), then 6 (read as before the move: `:moved`, `:gone`, `:history`, with the renamed basename read as its old path) and 7 (`:moved_with_line`). Frames per D3: a link resolves from the document's folder; a bare path in an app document from `app/`, in a root document from the repository root; an address from the root. Exempt and kept are applied by `Check` (T3), not here.

**Test cases:** one per criterion, each in a sandbox built with `build_move_sandbox`:
- `moved: a root link to a moved spec` (AC-1.1); `moved: ci.yml and .github/workflows/ci.yml` with `app.yml` present (AC-1.2).
- `history: a path no tree held` (AC-1.3).
- `pinned: a pointer and a sha address` (AC-1.4); `pinned: a tag, HEAD and origin/main prefixes` (AC-1.13).
- `moved: bare orca.yaml and ../../north-star.md in an app document` (AC-1.5).
- `ok: bin/ci and config/ci.rb bare in an app document; moved: a bare docs/specs path in a root document` (AC-1.6).
- `moved: a main address; pinned: a sha address` (AC-1.7).
- `moved_with_line: ci.yml:136` (AC-1.8); `gone: existed before the move, nowhere now` (AC-1.9).
- `ambiguous: a bare name that now exists at the root and under app/` — Given a root document with bare `README.md`, with `README.md` and `app/README.md` both tracked and `README.md` held before the move, then `:ambiguous`; the same bare name in an app document is `:ok` (AC-1.17).
- `exits 0 on history` — AC-1.3's example also asserts `exit_status` is 0.
- `raises NoMoveCommit when .git-blame-ignore-revs is missing`, and `when it names a commit the history lacks`.

**Depends on:** T1
**Wave:** 1

### Task T3: Check, the exempt list and `KEPT`

**Implements:** D1, D6 | **Satisfies:** AC-1.11, AC-1.14, AC-1.15, AC-1.16
**Files:** Modify `script/path_references/check.rb`, `spec/script/path_references/check_spec.rb`
**Interfaces:**
- Consumes: `Layout`, `Verdict`, `Tokenizer` (T1, T2).
- Produces: constants `PathReferences::SWEPT` (the folders and two root files of D1), `EXEMPT` (an array of `PathReferences::Exemption = Data.define(:path, :reason)`: the folders of spec 095 and spec 097 and `app/docs/architecture/release-and-deploy.md`, with the Gate A reason), `KEPT` (an empty array of `PathReferences::Kept = Data.define(:file, :context, :token, :count, :reason)`); `Check#call` reads the swept files through `reader`, applies `Verdict`, then the exempt list (verdict `:exempt`; the references that would have been `:moved` go to `Result#would_be_moved`) and `KEPT` (for tokens that would be `:moved`, `:moved_with_line`, `:gone` or `:ambiguous`); `Result#stale_kept` lists each entry whose count doesn't match or that matches nothing or names an `ok`/`pinned`/`pattern` token; `Result#outside_sweep` is an array of `Finding` for the other tracked `.md` files whose verdict is `:moved`, `:moved_with_line`, `:gone` or `:ambiguous`, ordered with `app/.claude/rules/` and `app/.claude/skills/` first (counts per file are derived from it). Exempt relabels only a verdict that reaches step 4 (never `ok`, `pinned` or `pattern`). A `KEPT` entry's `count` is the number of occurrences of its `token` on the lines of its `file` that contain its `context`. The script never reads a path under `.kamal/`, `deploy/` or `storage/`, a `.env*` file or `config/master.key`, tracked or not, `.md` or not (it skips them before the reader is called).

**Test cases:**
- `counts an exempt document's moved reference as exempt` — Given an `EXEMPT` folder with a moved link, then `:exempt`, `would_be_moved` has it, exit 0 (AC-1.11, AC-1.15).
- `keeps a ruled reference` — Given a `KEPT` entry for a moved token with a context and count 1, then `:kept`, exit 0 (AC-1.14).
- `reports a stale entry when its count is wrong` — Given the token twice on the line and count 1, or an entry that matches nothing, or an entry naming an `ok` token, then three stale entries and exit 1; and an entry that names a `pinned` token is stale too (AC-1.16).
- `orders the outside section with rules and skills first` — Given moved references in `app/docs/lessons/x.md` and `app/.claude/rules/y.md`, then `outside_sweep` lists the rules file's finding first.
- `skips what it must not read` — Given a tracked `deploy/ops.md` and a tracked `.kamal/notes.md`, then the reader is never called for them.

**Depends on:** T2
**Wave:** 1

### Task T4: Report, flags and what the script opens

**Implements:** D1, D6, Contracts | **Satisfies:** AC-1.12, AC-3.7, AC-3.8
**Files:** Create `script/path_references/report.rb`, `spec/script/path_references/report_spec.rb`; Modify `script/path_references/check.rb`.
**Interfaces:**
- Consumes: `Result` (T3).
- Produces: `PathReferences::Report.new(result).to_s(list: false) -> String` (counts per folder and per kind: ok, pinned, pattern, history, exempt, kept, moved, moved with a line, gone, ambiguous, stale `KEPT`; then the section "outside the sweep"); with `list: true` every finding (`moved`, `moved with a line`, `gone`, `ambiguous`, the exempt files' would-be-moved and the outside-sweep references) with `file:line`. `PathReferences.main(argv, out:, root:, exempt:, kept:)` (T0's signature) parses `--list`, `--rewrite`, `--only PREFIX` (repeatable; a prefix of the repository-relative path, such as `app/docs/specs/` or `docs/roadmap.md`), `--form link|path|address` and returns the exit status; run as `ruby script/path_references/check.rb [flags]` from `app/`, it finds the repository root with `git rev-parse --show-toplevel`.

**Test cases:**
- `opens no file it must not` — Given a sandbox where `.kamal/secrets`, `deploy/ops.md` (a tracked `.md`), `.env.test`, `storage/db.sqlite3` and `config/master.key` exist, and spies (`allow(File).to receive(:open)`, `:read`, `:binread`, `:foreach`, `and_call_original`, recording paths under the sandbox), then the recorded paths are only the swept and the reported-only tracked `.md` files and `.git-blame-ignore-revs`, and none of the five (AC-1.12; Review Focus 4).
- `lists the exempt files' would-be-moved references` — Given an exempt file with two moved links, `--list` prints both with file and line (AC-3.7).
- `prints the outside section on its own` — Given moved references in `.claude/rules/`, `--list` prints them under "outside the sweep" with `file:line`, and the report's counts per file are derived from the same list (AC-3.8).
- `exit status` — `main(argv, out:, root: sandbox, kept: [])` returns 1 with a `moved` reference, then with a `moved, with a line`, a `gone`, an `ambiguous` one, or a stale `KEPT` entry, each its own example; and 0 with none (the exit-1 conditions of the Contracts).
- `rejects a prefix that matches nothing` — Given `--only app/nope/`, then `main` prints an error and returns 2 (an invalid call, not a silent 0); `--form` takes `link`, `path` or `address` as symbols and rejects any other.

**Depends on:** T3
**Wave:** 1

### Task T5: The rewrite

**Implements:** D5 | **Satisfies:** AC-1.5 (the rewrite), AC-2.1, AC-2.2, AC-2.3, AC-2.4
**Files:** Create `script/path_references/rewrite.rb`, `spec/script/path_references/rewrite_spec.rb`; Modify `script/path_references/check.rb`.
**Interfaces:**
- Consumes: `Check#call` findings (T3).
- Produces: `PathReferences::Rewrite.new(check)#call(only: [], form: nil) -> Integer`: for each `:moved` finding (files under any `only` prefix; the given `form`) replaces the token by column, highest column first, and writes the file; a link is recomputed relative to the document with its fragment and trailing `/`; a bare path takes `../` (app document, root file or folder) or `app/` (root document), written in the document's frame; the renamed workflow is `.github/workflows/app.yml` in a root document, the bare basename `ci.yml` becomes `app.yml`; an address keeps its `main` and takes the current place. Never touches `:pinned`, `:history`, `:pattern`, `:exempt`, `:kept`, `:moved_with_line`.

**Test cases:**
- `changes only the token` — Given a line with other text around a moved link, then the diff of that line is the token only, and the returned count equals the tokens changed (AC-2.1).
- `is idempotent` — Running twice: the second returns 0 and changes nothing (AC-2.2).
- `leaves what isn't moved` — Given pinned, history, pattern, exempt, kept and moved-with-line tokens, then none changes (AC-2.3).
- `rewrites only the moved token on a line that also holds a pinned pointer` — Given `` `git show <sha>^:docs/specs/001-x/plan.md` and [plan](specs/001-x/plan.md) `` where the link is moved, then only the link changes (AC-2.4).
- `writes each bare path in its document's own frame` — Given bare `orca.yaml` in an app doc, bare `docs/specs/001-x/spec.md` and bare `.claude/memory/foundation.md` in a root doc, `ci.yml`, then `../orca.yaml`, `app/docs/specs/001-x/spec.md`, `app/.claude/memory/foundation.md`, `app.yml`.
- `recomputes a link relative to the document` — `../../north-star.md` from `app/docs/specs/001-x/spec.md` becomes `../../../../docs/north-star.md` (AC-1.5).
- `filters by prefix and form` — `only: ["app/docs/adr/"]` leaves the other folders; `form: :address` leaves links.

**Depends on:** T4
**Wave:** 1

### Task T6: The script's header, quality pass and first report

**Implements:** D6, Contracts | **Satisfies:** AC-3.1
**Files:** Modify `script/path_references/*.rb` (header comments only: why each rule is what it is, citing spec 097 decisions); Create `docs/specs/097-path-references/reports/first.txt`.
**Interfaces:** none new.

**Test cases:**
- `bin/rubocop script/path_references spec/script/path_references spec/support/path_references_sandbox.rb` passes; `bin/rspec spec/script/path_references` passes.
- Run `ruby script/path_references/check.rb --list > docs/specs/097-path-references/reports/first.txt` against the real repository **before any document changes**: `moved` is greater than 0 (the failing test) and the exit status is 1. Read the report: counts per folder and kind, the exempt files' would-be-moved list, and the "outside the sweep" section. Record the counts in `progress.md`. If a verdict looks wrong in a sample of 20 `moved`, 20 `history` and 20 `pinned` lines, fix the rule in the script (with a new example) before the report is committed.

**Depends on:** T5
**Wave:** 1

Commits for T1 to T7: one each, `chore(script): …` for code and `test(097): …` for examples that precede it; T6's report commit is `docs(specs): spec 097 first path-reference report (N moved)`.

### Task T7: Rule `KEPT` from the first report, before any rewrite

**Implements:** D6 | **Satisfies:** AC-1.14 (the real entries)
**Files:** Modify `script/path_references/check.rb` (the `KEPT` list), `spec/script/path_references/check_spec.rb` only if a rule gap shows
**Interfaces:** `PathReferences::Kept` entries as T3: `file` (repository-relative), `context` (a piece of the line's text), `token`, `count` (the occurrences of the token on lines of that file that hold the context), `reason`.

**Test cases:**
- Given `reports/first.txt`, read every `moved` reference that is a line the move's own record quotes (a verification file's output, a pin written in prose as `ci.yml:137` at a commit, a line a later document wrote on purpose with the old name such as the specs index's "names `ci.yml`" rows, a file deleted after the move) and add one `KEPT` entry for each, with its reason. The `moved, with a line` ones (the `ci.yml:N` references) are not kept here: T12 decides them by hand.
- Given the entries, when the script runs, then each is `:kept` and the report shows no stale entry; the `moved` count falls by the number of occurrences kept.
- This task comes before every rewrite because a mechanical rewrite of a quoted-evidence line would have to be undone by hand (spec decision 6, AC-3.4).

**Depends on:** T6
**Wave:** 1

Commit: `chore(script): record the references kept on purpose (#482, N entries)`.

## Wave 2: Mechanical rewrites

Each task runs `ruby script/path_references/check.rb --rewrite --only <prefix> [--form …]`, reads the count it prints, checks a sample of 10 changed lines with `git diff --word-diff` (only the token differs) and the count against `git diff --numstat`, runs the script again to see the finding count fall by the same number, and commits with the count in the message. No hand edit in the commit. A commit that touches a shipped spec names #482 (the exception of the maintainer's ruling, spec 097 decision 7).

### Task T8: Root documents

**Implements:** D5 | **Satisfies:** AC-3.4
**Files:** Modify `../docs/roadmap.md`, `../docs/north-star.md` (rewrite only; `--only docs/roadmap.md --only docs/north-star.md`)
**Interfaces:** Consumes the script's `--rewrite`/`--list` flags (T4, T5); produces no code.

**Test cases:** Given the report, then roadmap and north-star show zero `moved` after the run; every changed token now resolves (the script says so).
**Depends on:** T7
**Wave:** 2

Commit: `docs(roadmap): point root documents at app/ paths (#482, N changed)`.

### Task T9: Area docs and ADRs

**Implements:** D5 | **Satisfies:** AC-3.4
**Files:** Modify `docs/architecture/**` and `docs/adr/**` except the exempt `release-and-deploy.md` (`--only app/docs/architecture/`, then `--only app/docs/adr/`).
**Interfaces:** Consumes the script's `--rewrite`/`--list` flags (T4, T5); produces no code.

**Test cases:** zero `moved` under those prefixes after the run; then `bin/yard doc` builds without warnings (the area docs now link to root files, and a break is cheaper found here than at T15).
**Depends on:** T8
**Wave:** 2

Two commits: `docs(architecture): … (#482, N changed)` and `docs(adr): … (#482, N changed)`.

### Task T10: Memory

**Implements:** D5 | **Satisfies:** AC-3.4
**Files:** Modify `.claude/memory/**` (`--only app/.claude/memory/`)
**Interfaces:** Consumes the script's `--rewrite`/`--list` flags (T4, T5); produces no code.

**Test cases:** zero `moved` under that prefix; `git diff --stat` shows whether `MEMORY.md` changed (its links are relative and are expected to still work; if it did change, read the diff).
**Depends on:** T9
**Wave:** 2

Commit: `docs(memory): point notes at real paths (#482, N changed)`.

### Task T11: Shipped specs by form

**Implements:** D5, D7 | **Satisfies:** AC-3.4
**Files:** Modify `docs/specs/**` except the exempt folders (`--only app/docs/specs/ --form link`, then `--form path`, then `--form address`)
**Interfaces:** Consumes the script's `--rewrite`/`--list` flags (T4, T5); produces no code.

**Test cases:** zero `moved` under `app/docs/specs/` after the three runs, except the `moved, with a line` and `KEPT` residue.
**Depends on:** T10
**Wave:** 2

Three commits: `docs(specs): fix links the move broke (#482, N changed)`, `… paths …`, `… addresses …`; each message says the exception it uses (spec 097 decision 7).

## Wave 3: By hand

### Task T12: Line references, `gone` and `ambiguous`

**Implements:** D4.7, D6 | **Satisfies:** AC-3.2 (the residue)
**Files:** Modify the files `--list` names as `moved, with a line`; Modify `script/path_references/check.rb` (a `KEPT` entry for a residue ruled "leave it"); Modify `spec/script/path_references/check_spec.rb` only if a rule gap is found.
**Interfaces:** `KEPT` entries as T3.
**Test cases:**
- Given each `ci.yml:N` reference, decide per reference: the new file with the checked line (open `.github/workflows/app.yml` at that line), or the new file with no line; never an unchecked number. Record each decision in the commit body.
- Given a `gone` or an `ambiguous` finding, rule it by hand (fix the path, or add a `KEPT` entry with a reason). Given a residue found only after the rewrites that is ruled "leave it", add a `KEPT` entry with the line's text, the token, the count and the reason.
- The script's exit status is 0 afterwards, with zero stale entries.
**Depends on:** T11
**Wave:** 3

Commits: `docs(specs): decide ci.yml line references by hand (#482)` (hand edits only) and, if any entry is added, `chore(script): keep the last residue on purpose (#482)`.

### Task T13: The rules in words

**Implements:** D7 | **Satisfies:** AC-4.1, AC-4.2, AC-4.3, AC-4.5
**Files:** Modify `CLAUDE.md`, `.claude/rules/documentation.md`, `docs/specs/README.md` (the Freezing paragraph), `.claude/skills/distill-feature/SKILL.md`, `.claude/memory/edit-specs-your-change-makes-stale.md`, `.claude/memory/MEMORY.md` (its one line), `.claude/memory/steering/architecture.md`, `../docs/repository-layout.md` (the `[#480]` tags only)
**Interfaces:** none new.

**Test cases:**
- `CLAUDE.md` says once that a bare path in an app document is relative to `app/` (AC-4.1): one sentence, placed where the paths are first used.
- `.claude/rules/documentation.md`, beside "Don't edit a shipped spec", records the one exception (a path the move broke, in a commit that names #482, changing nothing else in the line's meaning), citing the maintainer's ruling of 2026-12-18 and spec 097; typos and everything else still stay (AC-4.2).
- Each of the five places gets one clause pointing at that exception and nothing else changes (check with `git diff --word-diff`) (AC-4.5).
- `../docs/repository-layout.md`: remove the `[#480]` tag of a path only if the path exists now (check each tagged path with `git ls-files`); the legend that explains the tags, the `[#480](…)` issue links in the prose and `[#481]`/`[#483]` tags stay; no other line changes (check with `git diff --word-diff`) (AC-4.3). If its "Target and present" prose is stale, say so to the coordinator; don't edit it.
- A doc criterion is verified by reading, recorded in `verification.md` (`.claude/rules/testing.md`: no RSpec on prose).
**Depends on:** T12
**Wave:** 3

Commits: one per file group, `docs(…): …`, hand edits only.

## Wave 4: Merge, proof and review

### Task T14: Merge #481, rerun, last report

**Implements:** D1, D6 | **Satisfies:** AC-3.2, AC-3.3, AC-3.7, AC-3.8
**Files:** Create `docs/specs/097-path-references/reports/last.txt`
**Interfaces:** none new.

**Test cases:**
- After the coordinator says #481 has merged, merge `origin/main` (a merge, never a rebase), run the script again: exit 0 with zero `moved`, `moved, with a line`, `gone`, `ambiguous` and stale entries; if a document #481 added is flagged, fix it by the same rules (a new mechanical or hand commit) and rerun (AC-3.3).
- `ruby script/path_references/check.rb --list > reports/last.txt`; it carries the counts of history, pinned, pattern, exempt and kept, the exempt files' would-be-moved list (AC-3.7) and the "outside the sweep" section with rules and skills first (AC-3.8).
**Depends on:** T13
**Wave:** 4

Commit: `docs(specs): spec 097 last path-reference report`.

### Task T15: Verification evidence

**Implements:** all | **Satisfies:** AC-3.5, AC-3.6, AC-4.4
**Files:** Create `docs/specs/097-path-references/verification.md`, `docs/specs/097-path-references/evidence.md`
**Interfaces:** none new.

**Test cases:**
- Twenty changed references, sampled across the folders (roadmap, north-star, architecture, ADRs, memory, specs, in the three forms), each opened to see it resolves; the list and result go in `verification.md` (AC-3.6).
- The retirement pointers of three specs run: `git show <sha>^:docs/specs/NNN-…/plan.md` prints the plan (and for a pointer written since #507, `…^:app/docs/specs/…`), recorded (AC-3.6).
- A search for the old forms that the code-span parser can't see (`ci.yml` and `.github/workflows/ci.yml` outside code spans, with `git grep` ending `':!app/.kamal/secrets'`), recorded with what was found and done (spec decision 2, ruling 5).
- `config/ci.rb` has no step for this script (AC-3.5); `bin/ci checks` passes (with a coordinator slot); the index rows of 097 and 027 name the narrowing in both directions (AC-4.4).
- `verification.md` ends with `## Implementation review`, verdict on its first line; `evidence.md` carries `**Status:** PASS`.
**Depends on:** T14
**Wave:** 4

### Task T16: Integration verification

**Implements:** All decisions | **Satisfies:** All ACs
**Files:** Modify `docs/specs/097-path-references/verification.md` (the `## Implementation review` section), `docs/specs/097-path-references/evidence.md`, `docs/specs/097-path-references/progress.md`
**Interfaces:** none.

**Test cases:**
- `script examples` — Given the finished branch, when `bin/rspec spec/script/path_references` runs, then 0 failures.
- `bin/ci checks` — Given the finished branch (with a coordinator slot), when it runs, then it passes.
- `criteria` — Given every acceptance criterion of the spec, when each is checked against `verification.md`, then each has evidence.
- `review` — Given a read-only Opus subagent (`sdd-review` Mode B), at most two rounds, then `verification.md` carries `## Implementation review` with the verdict on its first line and `evidence.md` carries `**Status:** PASS`; then `session-wrap` and `distill-feature`, then push (slot), the draft pull request, CI, ready.

**Depends on:** All earlier waves
**Wave:** 4

Commit: `docs(specs): spec 097 verification and evidence`.
