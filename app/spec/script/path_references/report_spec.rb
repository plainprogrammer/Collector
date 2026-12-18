require "rails_helper"
require "tmpdir"
require "stringio"
require "open3"
require Rails.root.join("script/path_references/check").to_s

# Spec 097 decision 1, the Contracts and AC-1.12, AC-3.7, AC-3.8: what the report says, what the command line accepts and
# what the script opens. Each example runs against a real sandbox repository that has a "move" commit.
RSpec.describe PathReferences::Report, :git_sandbox, type: :model do
  include PathReferencesSandbox

  let(:dir) { Dir.mktmpdir }
  let(:old_layout) do
    {
      "docs/roadmap.md" => "root\n", "docs/north-star.md" => "star\n", "docs/specs/001-x/spec.md" => "# x\n",
      "orca.yaml" => "name: x\n", "lib/old.rb" => "old\n", ".github/workflows/ci.yml" => "name: ci\n"
    }
  end
  let(:rename) { { after_files: { ".github/workflows/app.yml" => "name: app\n" }, remove: [ ".github/workflows/ci.yml" ] } }

  after { FileUtils.remove_entry(dir) }

  def sandbox(files = {}, **options) = build_move_sandbox(dir, before: old_layout.merge(files), **options)

  # Runs the command line on the sandbox; returns the status and what it printed.
  def main(*argv, exempt: [])
    out = StringIO.new
    err = StringIO.new
    status = PathReferences.main(argv, out:, err:, root: dir, exempt:, kept: [])
    [ status, out.string, err.string ]
  end

  describe "#to_s" do
    it "gives the counts per kind and per folder, and the exempt and outside counts", :aggregate_failures do
      sandbox({ "docs/specs/001-x/plan.md" => "[s](spec.md) `lib/never.rb` `orca.yaml`\n", "docs/adr/0001.md" => "`git show 0123abc^:lib/old.rb`\n",
                "docs/specs/095-x/a.md" => "`orca.yaml` `orca.yaml`\n", "docs/lessons/l.md" => "`orca.yaml`\n" })
      result = PathReferences::Check.new(dir, exempt: [ PathReferences::Exemption.new(path: "app/docs/specs/095-x/", reason: "r") ], kept: []).call
      text = described_class.new(result).to_s
      expect(text).to match(/^\s*ok\s+1$/)
      expect(text).to match(/^\s*pinned\s+1$/)
      expect(text).to match(/^\s*history\s+1$/)
      expect(text).to match(/^\s*exempt\s+2$/)
      expect(text).to match(/^\s*moved\s+1$/)
      expect(text).to match(/^\s*moved, with a line\s+0$/)
      expect(text).to match(/^\s*stale KEPT entries\s+0$/)
      expect(text).to match(%r{^\s*app/docs/specs/\s+ok 1, history 1, exempt 2, moved 1$})
      expect(text).to match(%r{^\s*app/docs/adr/\s+pinned 1$})
      expect(text).to include("2 references would have been moved")
      expect(text).to match(%r{^\s*1\s+app/docs/lessons/l\.md$})
    end

    it "prints no per-reference lines without list" do
      sandbox({ "docs/roadmap.md" => "`orca.yaml`\n" }, stay: PathReferencesSandbox::DEFAULT_STAY - [ "docs/roadmap.md" ])
      text = described_class.new(PathReferences::Check.new(dir, exempt: [], kept: []).call).to_s
      expect(text).not_to include("app/docs/roadmap.md:1")
    end

    it "lists every finding, with file and line, when asked (AC-3.7)", :aggregate_failures do
      sandbox({ "docs/roadmap.md" => "a\n[s](specs/001-x/spec.md)\n", "docs/specs/001-x/plan.md" => "x `ci.yml:136` `lib/old.rb`\n" },
        **rename, remove: [ ".github/workflows/ci.yml", "app/lib/old.rb" ])
      text = described_class.new(PathReferences::Check.new(dir, exempt: [], kept: []).call).to_s(list: true)
      expect(text).to include("docs/roadmap.md:2: specs/001-x/spec.md -> app/docs/specs/001-x/spec.md")
      expect(text).to include("app/docs/specs/001-x/plan.md:1: ci.yml:136 -> .github/workflows/app.yml")
      expect(text).to include("app/docs/specs/001-x/plan.md:1: lib/old.rb")
    end

    it "lists the exempt documents' would-be-moved references with file and line (AC-3.7)", :aggregate_failures do
      sandbox({ "docs/specs/095-x/a.md" => "x\n`orca.yaml` and [n](../../north-star.md)\n" })
      exempt = [ PathReferences::Exemption.new(path: "app/docs/specs/095-x/", reason: "r") ]
      text = described_class.new(PathReferences::Check.new(dir, exempt:, kept: []).call).to_s(list: true)
      expect(text).to include("app/docs/specs/095-x/a.md:2: orca.yaml -> orca.yaml")
      expect(text).to include("app/docs/specs/095-x/a.md:2: ../../north-star.md -> docs/north-star.md")
    end

    it "prints the outside section on its own, rules and skills first, and its references with file:line (AC-3.8)", :aggregate_failures do
      sandbox({ ".claude/rules/y.md" => "x\n`orca.yaml`\n", "docs/lessons/l.md" => "`orca.yaml`\n", ".claude/skills/s.md" => "`orca.yaml` `orca.yaml`\n" })
      result = PathReferences::Check.new(dir, exempt: [], kept: []).call
      text = described_class.new(result).to_s(list: true)
      section = text[/^Outside the sweep.*\z/m]
      expect(section.scan(%r{^\s*\d+\s+(app/\S+)$}).flatten).to eq(%w[app/.claude/rules/y.md app/.claude/skills/s.md app/docs/lessons/l.md])
      expect(section).to include("app/.claude/rules/y.md:2: moved: orca.yaml -> orca.yaml")
      expect(text.index("app/.claude/rules/y.md:2")).to be > text.index("Outside the sweep")
    end

    it "says there is nothing in the rules and the skills when other folders have findings (AC-3.8)", :aggregate_failures do
      sandbox({ "docs/lessons/l.md" => "`orca.yaml`\n" })
      section = described_class.new(PathReferences::Check.new(dir, exempt: [], kept: []).call).to_s[/^Outside the sweep.*\z/m]
      expect(section).to match(%r{^\s*0\s+app/\.claude/rules/$}).and match(%r{^\s*0\s+app/\.claude/skills/$})
      expect(section.index("app/.claude/skills/")).to be < section.index("app/docs/lessons/l.md")
    end

    it "says it too when nothing outside the sweep needs a fix (AC-3.8)", :aggregate_failures do
      sandbox
      section = described_class.new(PathReferences::Check.new(dir, exempt: [], kept: []).call).to_s[/^Outside the sweep.*\z/m]
      expect(section).to match(%r{^\s*0\s+app/\.claude/rules/$}).and match(%r{^\s*0\s+app/\.claude/skills/$})
    end

    it "names a stale KEPT entry" do
      sandbox
      entry = PathReferences::Kept.new(file: "docs/roadmap.md", context: "c", token: "orca.yaml", count: 1, reason: "r")
      text = described_class.new(PathReferences::Check.new(dir, exempt: [], kept: [ entry ]).call).to_s
      expect(text).to include("Stale KEPT entries").and include("docs/roadmap.md: orca.yaml")
    end
  end

  describe ".main (the command line)" do
    it "returns 0 and prints the report when nothing is left that the move broke", :aggregate_failures do
      sandbox({ "docs/roadmap.md" => "`docs/north-star.md` `lib/never.rb`\n" })
      status, out, = main
      expect(status).to eq(0)
      expect(out).to include("Path references")
    end

    it "returns 1 for a moved reference" do
      sandbox({ "docs/roadmap.md" => "`docs/specs/001-x/spec.md`\n" })
      expect(main.first).to eq(1)
    end

    it "returns 1 for a moved reference with a line" do
      sandbox({ "docs/roadmap.md" => "`ci.yml:136`\n" }, **rename)
      expect(main.first).to eq(1)
    end

    it "returns 1 for a gone reference" do
      sandbox({ "docs/roadmap.md" => "`lib/old.rb`\n" }, remove: [ "app/lib/old.rb" ])
      expect(main.first).to eq(1)
    end

    it "returns 1 for an ambiguous reference" do
      sandbox({ "README.md" => "app readme\n", "docs/roadmap.md" => "`README.md`\n" }, after_files: { "README.md" => "root readme\n" })
      expect(main.first).to eq(1)
    end

    it "returns 1 for a stale KEPT entry" do
      sandbox
      entry = PathReferences::Kept.new(file: "docs/roadmap.md", context: "c", token: "orca.yaml", count: 1, reason: "r")
      expect(PathReferences.main([], out: StringIO.new, root: dir, exempt: [], kept: [ entry ])).to eq(1)
    end

    it "prints --list's findings and returns the same status", :aggregate_failures do
      sandbox({ "docs/roadmap.md" => "\n`docs/specs/001-x/spec.md`\n" })
      status, out, = main("--list")
      expect(status).to eq(1)
      expect(out).to include("docs/roadmap.md:2: docs/specs/001-x/spec.md -> app/docs/specs/001-x/spec.md")
    end

    it "rejects a prefix that matches nothing with status 2 and a message (invalid call)", :aggregate_failures do
      sandbox
      status, out, err = main("--rewrite", "--only", "app/nope/")
      expect(status).to eq(2)
      expect(out).to eq("")
      expect(err).to include("app/nope/")
    end

    it "rejects a form other than link, path or address, and flags it does not know", :aggregate_failures do
      sandbox
      expect(main("--rewrite", "--form", "prose").first).to eq(2)
      expect(main("--form").first).to eq(2)
      expect(main("--frobnicate").first).to eq(2)
      expect(main("stray").first).to eq(2)
    end

    it "rejects --only and --form without --rewrite, and --rewrite with --list" do
      sandbox
      expect([ main("--only", "docs/").first, main("--form", "link").first, main("--rewrite", "--list").first ]).to eq([ 2, 2, 2 ])
    end

    it "answers a failed Git call with status 2 and a message, not a backtrace", :aggregate_failures do
      sandbox
      File.write(File.join(dir, ".git", "index"), "not an index")
      status, out, err = main
      expect(status).to eq(2)
      expect(out).to eq("")
      expect(err).to include("git ls-files").and include("failed")
    end

    it "says what to do when the move commit can't be found (status 2)", :aggregate_failures do
      sandbox
      File.write(File.join(dir, ".git-blame-ignore-revs"), "# nothing\n")
      status, out, err = main
      expect(status).to eq(2)
      expect(out).to eq("")
      expect(err).to include("names no commit")
    end
  end

  # Runs the block with the file readers of File watched (the plan's one exception to "no mocks": the spy calls the real
  # method); returns the paths under the sandbox that were opened, relative to it.
  def record_opened_files
    opened = []
    %i[open read binread foreach readlines].each do |method|
      allow(File).to receive(method).and_wrap_original do |original, *args, **options, &block|
        opened << args.first.to_s
        original.call(*args, **options, &block)
      end
    end
    yield
    opened.select { it.start_with?(dir) }.map { it.delete_prefix("#{dir}/") }.uniq.sort
  end

  describe "what the script opens (AC-1.12)" do
    let(:ignored) { { ".gitignore" => ".env.test\nstorage/\nconfig/master.key\n", ".env.test" => "T=1\n", "storage/db.sqlite3" => "x", "config/master.key" => "k" } }

    it "opens no file outside the swept documents and the blame-ignore file", :aggregate_failures do
      sandbox(ignored.merge(".kamal/secrets" => "SECRET\n", "deploy/ops.md" => "`orca.yaml`\n", "docs/lessons/l.md" => "`orca.yaml`\n",
        "docs/specs/001-x/plan.md" => "`orca.yaml`\n"), stay: PathReferencesSandbox::DEFAULT_STAY + [ ".gitignore" ])
      expect(File.exist?(File.join(dir, ".env.test")) && File.exist?(File.join(dir, "config/master.key"))).to be(true)
      expect(git!(dir, "ls-files").split("\n")).to include("app/.kamal/secrets", "app/deploy/ops.md")
      opened = record_opened_files { main }
      tracked_documents = git!(dir, "ls-files", "*.md").split("\n").reject { it.start_with?("app/deploy/") }
      expect(opened).to eq((tracked_documents + [ ".git-blame-ignore-revs" ]).sort)
      expect(opened.grep(%r{\.kamal|\.env|storage|master\.key|deploy})).to eq([])
    end
  end

  describe "run as a script" do
    it "finds the repository root from a subfolder, with the git variables of a hook cleared, and exits with the status", :aggregate_failures do
      sandbox({ "docs/roadmap.md" => "`docs/specs/001-x/spec.md`\n" })
      script = Rails.root.join("script/path_references/check.rb").to_s
      out, _err, status = Open3.capture3({ "GIT_DIR" => "/nonexistent", "GIT_INDEX_FILE" => "/nonexistent" }, RbConfig.ruby, script, "--list", chdir: File.join(dir, "app"))
      expect(status.exitstatus).to eq(1)
      expect(out).to include("docs/roadmap.md:1: docs/specs/001-x/spec.md -> app/docs/specs/001-x/spec.md")
    end
  end
end
