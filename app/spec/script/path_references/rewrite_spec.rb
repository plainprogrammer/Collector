require "rails_helper"
require "tmpdir"
require "stringio"
require Rails.root.join("script/path_references/check").to_s

# Spec 097 decision 5, AC-1.5 (the rewrite), AC-2.1 to AC-2.4: the rewrite changes the token of a moved reference, in its
# document's own frame, and nothing else. Each example runs on a real sandbox repository that has a "move" commit.
RSpec.describe PathReferences::Rewrite, :git_sandbox, type: :model do
  include PathReferencesSandbox

  let(:dir) { Dir.mktmpdir }
  let(:repository) { "https://github.com/plainprogrammer/wyrmshoard" }
  let(:old_layout) do
    {
      "docs/roadmap.md" => "root\n", "docs/north-star.md" => "star\n", "docs/specs/001-x/spec.md" => "# x\n",
      "docs/specs/001-x/plan.md" => "# plan\n", "docs/adr/0001-a.md" => "# adr\n", ".claude/memory/foundation.md" => "# f\n",
      "orca.yaml" => "name: x\n", "lib/old.rb" => "old\n", ".github/workflows/ci.yml" => "name: ci\n"
    }
  end
  let(:rename) { { after_files: { ".github/workflows/app.yml" => "name: app\n" }, remove: [ ".github/workflows/ci.yml" ] } }

  after { FileUtils.remove_entry(dir) }

  def sandbox(files = {}, **options) = build_move_sandbox(dir, before: old_layout.merge(files), **options)

  def check(exempt: [], kept: []) = PathReferences::Check.new(dir, exempt:, kept:)

  def rewrite(exempt: [], kept: [], **options) = described_class.new(check(exempt:, kept:)).call(**options)

  def document(path) = File.read(File.join(dir, path))

  it "changes only the token, and returns the number of tokens changed (AC-2.1)", :aggregate_failures do
    sandbox({ "docs/roadmap.md" => "before [a](specs/001-x/spec.md#top) after, and `docs/specs/001-x/plan.md:3`.\nnext line `bin/x` stays\n" })
    expect(rewrite).to eq(2)
    expect(document("docs/roadmap.md")).to eq(
      "before [a](../app/docs/specs/001-x/spec.md#top) after, and `app/docs/specs/001-x/plan.md:3`.\nnext line `bin/x` stays\n"
    )
  end

  it "changes nothing the second time and returns 0 (AC-2.2)", :aggregate_failures do
    sandbox({ "docs/roadmap.md" => "[a](specs/001-x/spec.md) `docs/specs/001-x/plan.md` #{repository}/blob/main/docs/adr/0001-a.md\n",
              "docs/specs/001-x/spec.md" => "`orca.yaml` [n](../../north-star.md) `ci.yml`\n" }, **rename)
    expect(rewrite).to eq(6)
    after_first = %w[docs/roadmap.md app/docs/specs/001-x/spec.md].map { document(it) }
    expect(rewrite).to eq(0)
    expect(%w[docs/roadmap.md app/docs/specs/001-x/spec.md].map { document(it) }).to eq(after_first)
    expect(check.call.counts).to include(moved: 0)
  end

  it "leaves pinned, history, pattern, exempt, kept and moved-with-a-line tokens (AC-2.3)", :aggregate_failures do
    line = "`git show 0123abc^:docs/specs/001-x/plan.md` `lib/never.rb` `docs/specs/NNN-*/plan.md` `ci.yml:136` `orca.yaml`\n"
    sandbox({ "docs/specs/001-x/spec.md" => line, "docs/specs/095-x/a.md" => "`orca.yaml` [n](../../north-star.md)\n",
              "docs/specs/001-x/plan.md" => "ruled `orca.yaml`\n" }, **rename)
    entry = PathReferences::Kept.new(file: "app/docs/specs/001-x/plan.md", context: "ruled", token: "orca.yaml", count: 1, reason: "r")
    exempt = [ PathReferences::Exemption.new(path: "app/docs/specs/095-x/", reason: "r") ]
    exempt_text = document("app/docs/specs/095-x/a.md")
    kept_text = document("app/docs/specs/001-x/plan.md")
    expect(rewrite(exempt:, kept: [ entry ])).to eq(1)
    expect(document("app/docs/specs/001-x/spec.md")).to eq(line.sub("`orca.yaml`", "`../orca.yaml`"))
    expect(document("app/docs/specs/095-x/a.md")).to eq(exempt_text)
    expect(document("app/docs/specs/001-x/plan.md")).to eq(kept_text)
  end

  it "rewrites only the moved token on a line that also holds a pinned pointer (AC-2.4)", :aggregate_failures do
    pinned = "`git show 0123abc^:docs/specs/001-x/plan.md`"
    sandbox({ "docs/roadmap.md" => "#{pinned} and [plan](specs/001-x/plan.md)\n`docs/specs/001-x/plan.md` then #{pinned}\n" })
    expect(rewrite).to eq(2)
    expect(document("docs/roadmap.md")).to eq(
      "#{pinned} and [plan](../app/docs/specs/001-x/plan.md)\n`app/docs/specs/001-x/plan.md` then #{pinned}\n"
    )
  end

  it "replaces several tokens on one line, highest column first, so no offset moves", :aggregate_failures do
    sandbox({ "docs/roadmap.md" => "[a](specs/001-x/spec.md) [b](specs/001-x/plan.md) `docs/specs/001-x/spec.md`\n" })
    expect(rewrite).to eq(3)
    expect(document("docs/roadmap.md")).to eq(
      "[a](../app/docs/specs/001-x/spec.md) [b](../app/docs/specs/001-x/plan.md) `app/docs/specs/001-x/spec.md`\n"
    )
  end

  it "writes each bare path in its document's own frame", :aggregate_failures do
    text = "`orca.yaml` `docs/north-star.md` `ci.yml` `.github/workflows/ci.yml`\n"
    sandbox({ "docs/specs/001-x/spec.md" => text, "docs/roadmap.md" => "`docs/specs/001-x/spec.md` `.claude/memory/foundation.md` `ci.yml` `.github/workflows/ci.yml`\n" },
      **rename)
    expect(rewrite).to eq(8)
    expect(document("app/docs/specs/001-x/spec.md")).to eq("`../orca.yaml` `../docs/north-star.md` `app.yml` `../.github/workflows/app.yml`\n")
    expect(document("docs/roadmap.md")).to eq("`app/docs/specs/001-x/spec.md` `app/.claude/memory/foundation.md` `app.yml` `.github/workflows/app.yml`\n")
  end

  it "recomputes a link relative to the document, keeping its fragment and trailing slash (AC-1.5)", :aggregate_failures do
    sandbox({ "docs/specs/001-x/spec.md" => "[n](../../north-star.md#why) [s](../)\n", "docs/roadmap.md" => "[s](specs/) [r](/docs/specs/001-x/spec.md)\n" })
    expect(rewrite).to eq(3)
    expect(document("app/docs/specs/001-x/spec.md")).to eq("[n](../../../../docs/north-star.md#why) [s](../)\n")
    expect(document("docs/roadmap.md")).to eq("[s](../app/docs/specs/) [r](/app/docs/specs/001-x/spec.md)\n")
  end

  it "keeps main in an address and gives it the current place, with its fragment", :aggregate_failures do
    sandbox({ "docs/roadmap.md" => "[a](#{repository}/blob/main/docs/specs/001-x/spec.md#top) #{repository}/tree/main/docs/specs/\n" })
    expect(rewrite).to eq(2)
    expect(document("docs/roadmap.md")).to eq(
      "[a](#{repository}/blob/main/app/docs/specs/001-x/spec.md#top) #{repository}/tree/main/app/docs/specs/\n"
    )
  end

  it "limits the rewrite to a prefix and to a form", :aggregate_failures do
    text = "[a](#{repository}/blob/main/docs/adr/0001-a.md) [b](../../north-star.md)\n"
    sandbox({ "docs/adr/0002-b.md" => "`orca.yaml` [n](../north-star.md)\n", "docs/specs/001-x/spec.md" => text, "docs/roadmap.md" => "`docs/adr/0001-a.md`\n" })
    adr = document("app/docs/adr/0002-b.md")
    expect(rewrite(only: [ "app/docs/specs/" ], form: :address)).to eq(1)
    expect(document("app/docs/specs/001-x/spec.md")).to eq("[a](#{repository}/blob/main/app/docs/adr/0001-a.md) [b](../../north-star.md)\n")
    expect(document("app/docs/adr/0002-b.md")).to eq(adr)
    expect(rewrite(only: [ "app/docs/adr/", "docs/roadmap.md" ])).to eq(3)
    expect(document("app/docs/adr/0002-b.md")).to eq("`../orca.yaml` [n](../../../docs/north-star.md)\n")
    expect(document("app/docs/specs/001-x/spec.md")).to include("[b](../../north-star.md)")
  end

  it "never touches a document outside the sweep" do
    sandbox({ "docs/lessons/l.md" => "`orca.yaml`\n" })
    expect { rewrite }.not_to(change { document("app/docs/lessons/l.md") })
  end

  describe "PathReferences.main --rewrite" do
    def main(*argv)
      out = StringIO.new
      [ PathReferences.main(argv, out:, err: StringIO.new, root: dir, exempt: [], kept: []), out.string ]
    end

    it "prints the count it changed and returns 0, then prints 0 the second time", :aggregate_failures do
      sandbox({ "docs/roadmap.md" => "[a](specs/001-x/spec.md) `orca.yaml`\n" })
      expect(main("--rewrite", "--only", "docs/roadmap.md", "--form", "link")).to eq([ 0, "Changed 1 reference.\n" ])
      expect(main("--rewrite")).to eq([ 0, "Changed 0 references.\n" ])
    end

    it "accepts a prefix that matches a swept file or a folder" do
      sandbox({ "docs/roadmap.md" => "`docs/specs/001-x/spec.md`\n" })
      expect(main("--rewrite", "--only", "app/docs/specs/", "--only", "docs/roadmap.md").last).to eq("Changed 1 reference.\n")
    end
  end
end
