require "rails_helper"
require "tmpdir"
require Rails.root.join("script/path_references/check").to_s

# Spec 097: the contract of the path-reference script, each example on a real sandbox repository that has a "move" commit.
RSpec.describe PathReferences::Check, :git_sandbox, type: :model do # rubocop:disable RSpec/SpecFilePathFormat -- the file is script/path_references/check.rb
  include PathReferencesSandbox

  let(:dir) { Dir.mktmpdir }

  after { FileUtils.remove_entry(dir) }

  def verdicts(before:, after_files: {})
    build_move_sandbox(dir, before:, after_files:)
    described_class.new(dir).call.findings.map(&:verdict)
  end

  it "reports a moved link (AC-1.1)", :aggregate_failures do
    build_move_sandbox(dir, before: {
      "docs/roadmap.md" => "[spec](specs/001-x/spec.md)\n", "docs/specs/001-x/spec.md" => "# x\n"
    })
    result = described_class.new(dir).call
    expect(result.findings.map(&:verdict)).to eq([ :moved ])
    expect(result.findings.first.place).to eq("app/docs/specs/001-x/spec.md")
    expect(result.exit_status).to eq(1)
  end

  it "counts a never-existing path as history (AC-1.3)" do
    expect(verdicts(before: { "docs/roadmap.md" => "[x](specs/009-never/spec.md)\n" })).to eq([ :history ])
  end

  it "leaves a pinned pointer (AC-1.4)" do
    expect(verdicts(before: { "docs/roadmap.md" => "`git show 0123abc^:docs/specs/001-x/plan.md`\n" })).to eq([ :pinned ])
  end

  # Spec 097 decisions 1 and 6: the swept documents, the exempt list, the KEPT rulings and the documents outside the sweep.
  describe "the sweep, the exempt list and KEPT" do
    let(:old_layout) do
      {
        "docs/roadmap.md" => "root\n", "docs/north-star.md" => "star\n", "docs/specs/001-x/spec.md" => "# x\n",
        "docs/specs/001-x/plan.md" => "# plan\n", "orca.yaml" => "name: x\n", "lib/old.rb" => "old\n"
      }
    end

    def run_check(files, exempt: [], kept: [], reader: File.method(:read), **sandbox)
      build_move_sandbox(dir, before: old_layout.merge(files), **sandbox)
      described_class.new(dir, reader:, exempt:, kept:).call
    end

    def exemption(path) = PathReferences::Exemption.new(path:, reason: "a reason")

    def kept(file, context, token, count) = PathReferences::Kept.new(file:, context:, token:, count:, reason: "ruled by hand")

    describe "the constants" do
      it "exempts spec 095's and 096's folders, release-and-deploy.md and this spec's folder, each with a reason", :aggregate_failures do
        expect(PathReferences::EXEMPT.map(&:path)).to eq(%w[
          app/docs/specs/095-move-app-into-app/ app/docs/specs/096-thin-root/ app/docs/architecture/release-and-deploy.md
          app/docs/specs/097-path-references/
        ])
        expect(PathReferences::EXEMPT.map(&:reason)).to all(match(/#480|#481|own examples/))
      end

      it "gives every hand ruling a file, a piece of its line, a token, a count and a reason (decision 6)", :aggregate_failures do
        expect(PathReferences::KEPT).to all(have_attributes(file: start_with("app/"), context: be_present, token: be_present,
          count: be_positive, reason: be_present))
      end

      it "sweeps the folders and the two root documents of decision 1" do
        expect(PathReferences::SWEPT).to eq(%w[
          app/docs/specs/ app/docs/adr/ app/docs/architecture/ app/.claude/memory/ docs/roadmap.md docs/north-star.md
        ])
      end
    end

    describe "the exempt list" do
      let(:files) { { "docs/specs/095-x/spec.md" => "`orca.yaml` and [n](../../north-star.md)\n" } }

      it "counts an exempt document's moved reference as exempt, and keeps it for the report (AC-1.11, AC-1.15)", :aggregate_failures do
        result = run_check(files, exempt: [ exemption("app/docs/specs/095-x/") ])
        expect(result.findings.map(&:verdict)).to eq([ :exempt, :exempt ])
        expect(result.would_be_moved.map { [ it.verdict, it.reference.line, it.place ] }).to eq([ [ :moved, 1, "orca.yaml" ], [ :moved, 1, "docs/north-star.md" ] ])
        expect(result.counts).to include(exempt: 2, moved: 0)
        expect(result.exit_status).to eq(0)
      end

      it "matches one file by its whole path" do
        result = run_check({ "docs/architecture/a.md" => "`orca.yaml`\n", "docs/architecture/b.md" => "`orca.yaml`\n" },
          exempt: [ exemption("app/docs/architecture/a.md") ])
        expect(result.findings.map(&:verdict)).to eq([ :exempt, :moved ])
      end

      it "relabels only what would have reached step 4: never ok, pinned or pattern", :aggregate_failures do
        text = "`docs/specs/001-x/spec.md` `git show 0123abc^:lib/x.rb` `docs/*.md` `lib/never.rb` `orca.yaml`\n"
        result = run_check({ "docs/specs/095-x/spec.md" => text }, exempt: [ exemption("app/docs/specs/095-x/") ])
        expect(result.findings.map(&:verdict)).to eq([ :ok, :pinned, :pattern, :exempt, :exempt ])
        expect(result.would_be_moved.size).to eq(1)
      end

      it "does not touch a document that is not on the list" do
        result = run_check(files, exempt: [ exemption("app/docs/specs/096-y/") ])
        expect(result.findings.map(&:verdict)).to eq([ :moved, :moved ])
      end
    end

    describe "the KEPT list" do
      let(:files) { { "docs/roadmap.md" => "see spec [a](specs/001-x/spec.md)\nsee spec twice [a](specs/001-x/spec.md) [b](specs/001-x/spec.md)\n" } }
      let(:token) { "specs/001-x/spec.md" }

      it "keeps a ruled reference, and only that one (AC-1.14)", :aggregate_failures do
        result = run_check(files, kept: [ kept("docs/roadmap.md", "see spec [a]", token, 1) ])
        expect(result.findings.map(&:verdict)).to eq(%i[kept moved moved])
        expect(result.counts).to include(kept: 1, moved: 2, stale_kept: 0)
      end

      it "keeps every occurrence when the count says so, and exits 0 (AC-1.14)", :aggregate_failures do
        result = run_check({ "docs/roadmap.md" => "twice [a](specs/001-x/spec.md) [b](specs/001-x/spec.md)\n" },
          kept: [ kept("docs/roadmap.md", "twice", token, 2) ])
        expect(result.findings.map(&:verdict)).to eq(%i[kept kept])
        expect(result.exit_status).to eq(0)
      end

      it "reports a stale entry when its count is wrong (AC-1.16)", :aggregate_failures do
        entry = kept("docs/roadmap.md", "twice", token, 1)
        result = run_check({ "docs/roadmap.md" => "twice [a](specs/001-x/spec.md) [b](specs/001-x/spec.md)\n" }, kept: [ entry ])
        expect(result.stale_kept).to eq([ entry ])
        expect(result.findings.map(&:verdict)).to eq(%i[moved moved])
        expect(result.exit_status).to eq(1)
      end

      it "reports an entry that matches nothing, one for a wrong context and one for a missing file as stale (AC-1.16)", :aggregate_failures do
        entries = [ kept("docs/roadmap.md", "see spec", "specs/009/none.md", 1), kept("docs/roadmap.md", "no such words", token, 1),
          kept("docs/gone.md", "see spec", token, 1) ]
        result = run_check(files, kept: entries)
        expect(result.stale_kept).to eq(entries)
        expect(result.exit_status).to eq(1)
      end

      it "reports an entry that names an ok, a pinned, a pattern or a history token as stale (AC-1.16)", :aggregate_failures do
        text = "ok [n](north-star.md) pinned `git show 0123abc^:lib/x.rb` pattern `docs/*.md` history `lib/never.rb`\n"
        entries = [ kept("docs/roadmap.md", "ok", "north-star.md", 1), kept("docs/roadmap.md", "pinned", "0123abc^:lib/x.rb", 1),
          kept("docs/roadmap.md", "pattern", "docs/*.md", 1), kept("docs/roadmap.md", "history", "lib/never.rb", 1) ]
        result = run_check({ "docs/roadmap.md" => text }, kept: entries)
        expect(result.stale_kept).to eq(entries)
        expect(result.findings.map(&:verdict)).to eq(%i[ok pinned pattern history])
        expect(result.exit_status).to eq(1)
      end

      it "reports an entry for an exempt document's token as stale, because exempt decides first" do
        entry = kept("docs/specs/095-x/spec.md", "orca", "orca.yaml", 1)
        result = run_check({ "docs/specs/095-x/spec.md" => "orca `orca.yaml`\n" }, exempt: [ exemption("app/docs/specs/095-x/") ], kept: [ entry ])
        expect(result.stale_kept).to eq([ entry ])
      end

      it "keeps a moved-with-a-line and a gone reference as well", :aggregate_failures do
        files = { "docs/specs/001-x/spec.md" => "pin `ci.yml:137` and `lib/old.rb`\n", ".github/workflows/ci.yml" => "name: ci\n", "lib/old.rb" => "old\n" }
        entries = [ kept("app/docs/specs/001-x/spec.md", "pin", "ci.yml:137", 1), kept("app/docs/specs/001-x/spec.md", "pin", "lib/old.rb", 1) ]
        result = run_check(files, kept: entries, after_files: { ".github/workflows/app.yml" => "name: app\n" },
          remove: [ ".github/workflows/ci.yml", "app/lib/old.rb" ])
        expect(result.findings.map(&:verdict)).to eq(%i[kept kept])
        expect(result.exit_status).to eq(0)
      end
    end

    describe "the documents outside the sweep" do
      it "lists their broken references only, with .claude/rules/ and .claude/skills/ first (AC-3.8)", :aggregate_failures do
        files = { "docs/lessons/x.md" => "`orca.yaml` and `lib/never.rb`\n", ".claude/skills/s/SKILL.md" => "`orca.yaml`\n",
                  ".claude/rules/y.md" => "`orca.yaml`\n", "docs/design-system/z.md" => "`orca.yaml`\n" }
        result = run_check(files)
        expect(result.outside_sweep.map { it.reference.file }).to eq(%w[
          app/.claude/rules/y.md app/.claude/skills/s/SKILL.md app/docs/design-system/z.md app/docs/lessons/x.md
        ])
        expect(result.outside_sweep.map(&:verdict)).to all(eq(:moved))
        expect(result.findings).to eq([])
        expect(result.exit_status).to eq(0)
      end

      it "reads a tracked symbolic link to a document once, as its target (CLAUDE.md is a link to AGENTS.md)", :aggregate_failures do
        result = run_check({ "docs/lessons/x.md" => "x\n" }, after_files: { "AGENTS.md" => "`lib/old.rb`\n" })
        File.symlink("AGENTS.md", File.join(dir, "CLAUDE.md"))
        git!(dir, "add", "CLAUDE.md")
        git!(dir, "commit", "-q", "-m", "a link")
        expect(result.outside_sweep.map { it.reference.file }).to eq([ "AGENTS.md" ])
        linked = described_class.new(dir, exempt: [], kept: []).call.outside_sweep.map { it.reference.file }
        expect(linked).to eq([ "AGENTS.md" ])
      end

      it "judges a swept root document by the same rules, and counts it among the findings" do
        expect(run_check({ "docs/roadmap.md" => "`docs/specs/001-x/spec.md`\n" }).counts).to include(moved: 1)
      end
    end

    describe "what it never reads" do
      it "skips a tracked .md under .kamal/, deploy/ or storage/ before the reader is called (AC-1.12)", :aggregate_failures do
        opened = []
        reader = ->(path) { File.read(path).tap { opened << path } }
        files = { "deploy/ops.md" => "`orca.yaml`\n", ".kamal/notes.md" => "`orca.yaml`\n", "storage/notes.md" => "`orca.yaml`\n",
                  "docs/lessons/x.md" => "`orca.yaml`\n" }
        result = run_check(files, reader:)
        expect(opened.map { it.delete_prefix("#{dir}/") }).to include("app/docs/lessons/x.md", ".git-blame-ignore-revs")
        expect(opened.grep(%r{deploy/|\.kamal/|storage/})).to eq([])
        expect(result.outside_sweep.map { it.reference.file }).to eq([ "app/docs/lessons/x.md" ])
      end
    end
  end
end
