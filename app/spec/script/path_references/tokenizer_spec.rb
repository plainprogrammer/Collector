require "rails_helper"
require Rails.root.join("script/path_references/check").to_s

# Spec 097 decision 2: what counts as a reference, and how a token is cut. The tokenizer reads text only, so these
# examples need no repository.
RSpec.describe PathReferences::Tokenizer, type: :model do # rubocop:disable RSpec/SpecFilePathFormat -- the file is script/path_references/tokenizer.rb
  let(:top_level) { Set["app", "bin", "config", "db", "docs", "orca.yaml", ".github", "Gemfile", "LICENSE"] }
  let(:renamed) { { "ci.yml" => ".github/workflows/ci.yml" } }
  let(:repository) { "https://github.com/plainprogrammer/wyrmshoard" }

  def tokens(text) = described_class.call("app/docs/x.md", text, top_level:, renamed_basenames: renamed)

  it "finds a link target and its fragment (AC-1.13)", :aggregate_failures do
    found = tokens("See [a](../x.md#h) here.\n")
    expect(found.size).to eq(1)
    expect(found.first).to have_attributes(
      file: "app/docs/x.md", line: 1, column: 8, form: :link, token: "../x.md#h", path: "../x.md", fragment: "#h", rev: nil, suffix: nil
    )
    expect("See [a](../x.md#h) here."[found.first.column, found.first.token.length]).to eq("../x.md#h")
  end

  it "keeps a trailing slash in the path of a link" do
    expect(tokens("[d](../specs/)\n").map(&:path)).to eq([ "../specs/" ])
  end

  it "skips schemes, anchors and mailto", :aggregate_failures do
    expect(tokens("[a](https://example.com/x) [b](#top) [c](mailto:a@b.c) [d]()\n")).to be_empty
  end

  it "finds a path in a code span and in a block", :aggregate_failures do
    found = tokens("Run `bin/ci` now.\n\n```sh\ncp orca.yaml x\n```\n")
    expect(found.map { [ it.form, it.path, it.line ] }).to eq([ [ :path, "bin/ci", 1 ], [ :path, "orca.yaml", 4 ] ])
  end

  it "reports the column of a token in a code span", :aggregate_failures do
    line = "Both `bin/ci` and `config/ci.rb` here"
    found = tokens("#{line}\n")
    expect(found.map(&:column)).to eq([ 6, 19 ])
    expect(found.map { line[it.column, it.token.length] }).to eq([ "bin/ci", "config/ci.rb" ])
  end

  it "does not read a link inside a code block" do
    expect(tokens("```\n[a](docs/x.md)\n```\n").map(&:form)).to eq([ :path ])
  end

  it "keeps a line suffix apart", :aggregate_failures do
    found = tokens("`ci.yml:136-140` and `config/ci.rb:7`\n")
    expect(found.map { [ it.path, it.suffix ] }).to eq([ [ "ci.yml", ":136-140" ], [ "config/ci.rb", ":7" ] ])
    expect(found.first.token).to eq("ci.yml:136-140")
  end

  it "removes trailing punctuation from a token" do
    expect(tokens("```\ncp bin/ci, config/ci.rb; orca.yaml.\n```\n").map(&:path)).to eq([ "bin/ci", "config/ci.rb", "orca.yaml" ])
  end

  it "cuts a token at quotes, parentheses and brackets" do
    expect(tokens("`say \"bin/ci\" (config/x.yml) [db/y]`\n").map(&:path)).to eq([ "bin/ci", "config/x.yml", "db/y" ])
  end

  it "ignores a leading slash (AC-1.13)" do
    expect(tokens("`/.github` and `/rails/LICENSE` and `/docs/x.md`\n")).to be_empty
  end

  # Found by the T11 rewrite (spec 097): `[`docs/roadmap.md`](../../roadmap.md)` is a link whose label names the file;
  # the label is display text, and rewriting it to `../docs/roadmap.md` would show a path nobody wrote on purpose.
  it "reads a code span that is a link's whole label as display text, not as a path", :aggregate_failures do
    found = tokens("[`docs/roadmap.md`](../../roadmap.md) and [see `docs/roadmap.md`](x.md) and `docs/roadmap.md`\n")
    expect(found.map { [ it.form, it.token ] }).to eq([
      [ :link, "../../roadmap.md" ], [ :path, "docs/roadmap.md" ], [ :link, "x.md" ], [ :path, "docs/roadmap.md" ]
    ])
  end

  it "finds only blob and tree addresses", :aggregate_failures do
    found = tokens("[a](#{repository}/blob/main/docs/x.md) #{repository}/issues/482 #{repository}/tree/main/app/docs/ " \
      "#{repository}/pull/3 https://github.com/plainprogrammer/Collector/blob/main/docs/x.md\n")
    expect(found.map { [ it.form, it.rev, it.path ] }).to eq([ [ :address, "main", "docs/x.md" ], [ :address, "main", "app/docs/" ] ])
  end

  it "reads an address in a code span once, with its fragment", :aggregate_failures do
    line = "`#{repository}/blob/0123abc/docs/x.md#L10`"
    found = tokens("#{line}\n")
    expect(found.size).to eq(1)
    expect(found.first).to have_attributes(form: :address, rev: "0123abc", path: "docs/x.md", fragment: "#L10")
    expect(line[found.first.column, found.first.token.length]).to eq("#{repository}/blob/0123abc/docs/x.md#L10")
  end

  it "reads a tag address as pinned input (AC-1.13)" do
    expect(tokens("[x](#{repository}/blob/v0.3.0/docs/x.md)\n")).to contain_exactly(have_attributes(form: :address, rev: "v0.3.0", path: "docs/x.md"))
  end

  describe ".pattern?" do
    [ "docs/specs/NNN-*/plan.md", "<sha>", "a{b,c}", "docs/$X", "docs/specs/…", "docs/...", "docs/x/*.md" ].each do |token|
      it "marks #{token} (AC-1.10)" do
        expect(described_class.pattern?(token)).to be(true)
      end
    end

    it "does not mark a plain path" do
      expect(described_class.pattern?("docs/specs/001-x/plan.md")).to be(false)
    end
  end

  it "keeps a pattern that names a top-level folder, for the verdict to count (AC-1.10)", :aggregate_failures do
    found = tokens("`docs/specs/NNN-*/plan.md` and `<sha>` and `docs/*.md`\n")
    expect(found.map(&:path)).to eq([ "docs/specs/NNN-*/plan.md", "docs/*.md" ])
    expect(found.map { described_class.pattern?(it.token) }).to all(be(true))
  end

  it "splits a revision prefix off a pointer", :aggregate_failures do
    found = tokens("`git show 0123abc^:docs/x.md`, `v0.2.1:db/schema.rb`, `HEAD:docs/x.md` and `origin/main:docs/x.md`\n")
    expect(found.map { [ it.form, it.rev, it.path ] }).to eq([
      [ :path, "0123abc^", "docs/x.md" ], [ :path, "v0.2.1", "db/schema.rb" ], [ :path, "HEAD", "docs/x.md" ], [ :path, "origin/main", "docs/x.md" ]
    ])
    expect(found.first.token).to eq("0123abc^:docs/x.md")
  end

  it "keeps a suffix after a revision" do
    expect(tokens("`0123abc:docs/x.md:12`\n").map { [ it.rev, it.path, it.suffix ] }).to eq([ [ "0123abc", "docs/x.md", ":12" ] ])
  end

  it "needs a top-level name or a root file (AC-1.13)", :aggregate_failures do
    expect(tokens("`models/lot.rb` and `lot.rb` and `./bin/ci`\n")).to be_empty
    expect(tokens("`orca.yaml`, `Gemfile` and `LICENSE`\n").map(&:path)).to eq(%w[orca.yaml Gemfile LICENSE])
  end

  it "does not take a bare folder name for a path" do
    expect(tokens("the `bin` and `docs` and `config` folders\n")).to be_empty
  end

  it "reads the bare basename of a renamed file" do
    expect(tokens("`ci.yml` and `ci.yml:136` and `other.yml`\n").map { [ it.path, it.suffix ] }).to eq([ [ "ci.yml", nil ], [ "ci.yml", ":136" ] ])
  end

  it "finds a path in plain prose only as an address" do
    expect(tokens("Edit bin/ci and orca.yaml by hand.\n")).to be_empty
  end

  it "keeps the references of a line in column order, with line numbers", :aggregate_failures do
    found = tokens("a [l](docs/a.md) `bin/ci`\nb\n`orca.yaml` [m](../b.md)\n")
    expect(found.map { [ it.line, it.column ] }).to eq([ [ 1, 6 ], [ 1, 18 ], [ 3, 1 ], [ 3, 16 ] ])
  end

  it "counts columns in characters, not bytes" do
    line = "é … `bin/ci`"
    expect(line[tokens("#{line}\n").first.column, 6]).to eq("bin/ci")
  end
end
