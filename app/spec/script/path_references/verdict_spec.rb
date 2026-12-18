require "rails_helper"
require "tmpdir"
require Rails.root.join("script/path_references/check").to_s

# Spec 097 decisions 3 and 4: where a reference resolves and what the move did to it. Each example builds a real
# repository with a "move" commit (PathReferencesSandbox), cuts a document's text into references with the tokenizer and
# judges them with the layout the repository gives.
RSpec.describe PathReferences::Verdict, :git_sandbox, type: :model do # rubocop:disable RSpec/SpecFilePathFormat -- the file is script/path_references/verdict.rb
  include PathReferencesSandbox

  let(:dir) { Dir.mktmpdir }
  let(:repository) { "https://github.com/plainprogrammer/wyrmshoard" }
  let(:old_layout) do
    {
      "docs/roadmap.md" => "root\n", "docs/north-star.md" => "star\n", "docs/specs/001-x/spec.md" => "# x\n",
      "bin/ci" => "#!/bin/sh\n", "config/ci.rb" => "ci\n", "orca.yaml" => "name: x\n", "lib/old.rb" => "old\n",
      ".github/workflows/ci.yml" => "name: ci\n"
    }
  end
  let(:rename) { { after_files: { ".github/workflows/app.yml" => "name: app\n" }, remove: [ ".github/workflows/ci.yml" ] } }

  after { FileUtils.remove_entry(dir) }

  # The findings for the references of one document (+file+ is its place after the move) in a sandbox.
  def findings_for(file, text, before: {}, after_files: {}, remove: [])
    build_move_sandbox(dir, before:, after_files:, remove:)
    layout = PathReferences::Layout.new(dir, PathReferences::Layout.move_sha(dir, File.method(:read)))
    verdict = described_class.new(layout)
    references = PathReferences::Tokenizer.call(file, text, top_level: layout.top_level, renamed_basenames: layout.renamed_basenames)
    references.map { verdict.call(it) }
  end

  def summary(findings) = findings.map { [ it.verdict, it.place ] }


  it "moved: a root link to a moved spec (AC-1.1)" do
    found = findings_for("docs/roadmap.md", "[spec](specs/001-x/spec.md)\n", before: old_layout)
    expect(summary(found)).to eq([ [ :moved, "app/docs/specs/001-x/spec.md" ] ])
  end

  it "moved: ci.yml and .github/workflows/ci.yml, in an app document and in a root document (AC-1.2)", :aggregate_failures do
    text = "`.github/workflows/ci.yml` and `ci.yml`\n"
    expected = [ [ :moved, ".github/workflows/app.yml" ], [ :moved, ".github/workflows/app.yml" ] ]
    expect(summary(findings_for("app/docs/a.md", text, before: old_layout, **rename))).to eq(expected)
    FileUtils.remove_entry(dir)
    FileUtils.mkdir_p(dir)
    expect(summary(findings_for("docs/roadmap.md", text, before: old_layout, **rename))).to eq(expected)
  end

  it "history: a path no tree held (AC-1.3)" do
    found = findings_for("docs/roadmap.md", "[x](specs/009-never/spec.md) and `lib/never.rb`\n", before: old_layout)
    expect(summary(found)).to eq([ [ :history, nil ], [ :history, nil ] ])
  end

  it "pinned: a pointer and a sha address (AC-1.4)" do
    text = "`git show 0123abc^:docs/specs/001-x/plan.md` and [p](#{repository}/blob/0123abc/docs/specs/001-x/plan.md)\n"
    expect(summary(findings_for("docs/roadmap.md", text, before: old_layout))).to eq([ [ :pinned, nil ], [ :pinned, nil ] ])
  end

  it "pinned: a tag, HEAD and origin/main prefixes and a tag address; a leading slash is no reference (AC-1.13)" do
    text = "`/.github` `/rails/LICENSE` `v0.2.1:lib/old.rb` `HEAD:docs/x.md` `origin/main:docs/x.md` #{repository}/blob/v0.3.0/docs/x.md\n"
    expect(findings_for("docs/roadmap.md", text, before: old_layout).map(&:verdict)).to eq([ :pinned ] * 4)
  end

  it "moved: bare orca.yaml and ../../north-star.md in an app document (AC-1.5)" do
    found = findings_for("app/docs/specs/001-x/spec.md", "`orca.yaml` and [n](../../north-star.md)\n", before: old_layout)
    expect(summary(found)).to eq([ [ :moved, "orca.yaml" ], [ :moved, "docs/north-star.md" ] ])
  end

  it "ok: bin/ci and config/ci.rb bare in an app document (AC-1.6)" do
    expect(summary(findings_for("app/docs/a.md", "`bin/ci` and `config/ci.rb`\n", before: old_layout))).to eq([ [ :ok, nil ], [ :ok, nil ] ])
  end

  it "moved: a bare docs/specs path in a root document (AC-1.6)" do
    found = findings_for("docs/roadmap.md", "`docs/specs/001-x/spec.md` and `docs/north-star.md`\n", before: old_layout)
    expect(summary(found)).to eq([ [ :moved, "app/docs/specs/001-x/spec.md" ], [ :ok, nil ] ])
  end

  it "moved: a main address; pinned: a sha address (AC-1.7)" do
    text = "[a](#{repository}/blob/main/docs/specs/001-x/spec.md) [b](#{repository}/blob/0123abc/docs/specs/001-x/spec.md)\n"
    expect(summary(findings_for("docs/roadmap.md", text, before: old_layout))).to eq([ [ :moved, "app/docs/specs/001-x/spec.md" ], [ :pinned, nil ] ])
  end

  it "ok: a main address that resolves now (AC-1.7)" do
    expect(findings_for("docs/roadmap.md", "#{repository}/tree/main/app/docs/\n", before: old_layout).map(&:verdict)).to eq([ :ok ])
  end

  it "moved_with_line: ci.yml:136, a renamed file, and a line on a file that only moved (AC-1.8)" do
    text = "`ci.yml:136` and `.github/workflows/ci.yml:7-9` and `orca.yaml:3`\n"
    found = findings_for("app/docs/a.md", text, before: old_layout, **rename)
    expect(summary(found)).to eq([ [ :moved_with_line, ".github/workflows/app.yml" ], [ :moved_with_line, ".github/workflows/app.yml" ], [ :moved, "orca.yaml" ] ])
  end

  it "gone: a path that existed before the move and exists nowhere now (AC-1.9)", :aggregate_failures do
    found = findings_for("app/docs/a.md", "`lib/old.rb` and `docs/north-star.md`\n", before: old_layout, remove: [ "app/lib/old.rb" ])
    expect(summary(found)).to eq([ [ :gone, nil ], [ :moved, "docs/north-star.md" ] ])
  end

  it "ambiguous: a bare name that now exists at the root and under app/ (AC-1.17)", :aggregate_failures do
    before = old_layout.merge("README.md" => "app readme\n")
    after = { after_files: { "README.md" => "root readme\n" } }
    expect(summary(findings_for("docs/roadmap.md", "`README.md`\n", before:, **after))).to eq([ [ :ambiguous, nil ] ])
    FileUtils.remove_entry(dir)
    FileUtils.mkdir_p(dir)
    expect(summary(findings_for("app/docs/a.md", "`README.md`\n", before:, **after))).to eq([ [ :ok, nil ] ])
  end

  it "ok: a bare root name that stayed, in a root document, when nothing of that name is under app/" do
    expect(summary(findings_for("docs/roadmap.md", "`orca.yaml`\n", before: old_layout))).to eq([ [ :ok, nil ] ])
  end

  it "pattern: a token that stands for many paths (AC-1.10)" do
    found = findings_for("docs/roadmap.md", "`docs/specs/NNN-*/plan.md` and `docs/*.md`\n", before: old_layout)
    expect(found.map(&:verdict)).to eq([ :pattern, :pattern ])
  end

  it "a link into a folder resolves, with its trailing slash" do
    expect(summary(findings_for("docs/roadmap.md", "[s](specs/)\n", before: old_layout))).to eq([ [ :moved, "app/docs/specs" ] ])
  end

  it "a link that escapes the repository is history" do
    expect(findings_for("docs/roadmap.md", "[s](../../../etc/passwd)\n", before: old_layout).map(&:verdict)).to eq([ :history ])
  end

  it "exits 0 when a run finds only history and ok references (AC-1.3)", :aggregate_failures do
    found = findings_for("docs/roadmap.md", "[x](specs/009-never/spec.md) and `docs/north-star.md`\n", before: old_layout)
    result = PathReferences::Result.new(findings: found, stale_kept: [], outside_sweep: [], would_be_moved: [])
    expect(result.exit_status).to eq(0)
    expect(result.counts).to include(history: 1, ok: 1, moved: 0, stale_kept: 0)
  end

  describe PathReferences::Result do # rubocop:disable RSpec/DescribeClass -- nested on purpose: the verdict's exit rule
    def result(*verdicts, stale: [])
      findings = verdicts.map { PathReferences::Finding.new(reference: nil, verdict: it, place: nil) }
      described_class.new(findings:, stale_kept: stale, outside_sweep: [], would_be_moved: [])
    end

    %i[moved moved_with_line gone ambiguous].each do |verdict|
      it "exits 1 for a #{verdict} reference" do
        expect(result(:ok, verdict).exit_status).to eq(1)
      end
    end

    it "exits 1 for a stale KEPT entry" do
      expect(result(:ok, stale: [ :entry ]).exit_status).to eq(1)
    end

    it "exits 0 for the verdicts that leave a document as it is", :aggregate_failures do
      expect(result(:ok, :pinned, :pattern, :history, :exempt, :kept).exit_status).to eq(0)
      expect(result.counts).to eq(
        ok: 0, pinned: 0, pattern: 0, exempt: 0, kept: 0, history: 0, moved: 0, moved_with_line: 0, gone: 0, ambiguous: 0, stale_kept: 0
      )
    end
  end
end
