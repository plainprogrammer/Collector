require "rails_helper"
require "tmpdir"
require Rails.root.join("script/path_references/check").to_s

# Spec 097 decisions 3 and 4: what the tree held before the move, what it holds now, and where the move commit is read from.
RSpec.describe PathReferences::Layout, :git_sandbox, type: :model do # rubocop:disable RSpec/SpecFilePathFormat -- the file is script/path_references/layout.rb
  include PathReferencesSandbox

  let(:dir) { Dir.mktmpdir }
  let(:layout) { described_class.new(dir, described_class.move_sha(dir, File.method(:read))) }

  after { FileUtils.remove_entry(dir) }

  def build(**)
    build_move_sandbox(
      dir, before: { "docs/north-star.md" => "x\n", "docs/specs/001-x/spec.md" => "x\n", "orca.yaml" => "x\n", ".github/workflows/ci.yml" => "x\n", "lib/old.rb" => "x\n" }, **
    )
  end

  it "reads the first-level names of the tree before the move" do
    build
    expect(layout.top_level).to eq(Set["docs", "orca.yaml", ".github", "lib", "app-filler.txt"])
  end

  it "knows a tracked file, a folder that holds one, and nothing else", :aggregate_failures do
    build
    expect(layout.tracked?("app/docs/specs/001-x/spec.md")).to be(true)
    expect(layout.tracked?("app/docs/specs")).to be(true)
    expect(layout.tracked?("app/docs/specs/")).to be(true)
    expect(layout.tracked?("docs/specs/001-x/spec.md")).to be(false)
    expect(layout.tracked?("docs")).to be(true) # the root keeps docs/north-star.md
    expect(layout.tracked?("app/nothing")).to be(false)
  end

  it "knows what the tree before the move held, as a file or a folder", :aggregate_failures do
    build
    expect(layout.existed_before?("docs/specs/001-x/spec.md")).to be(true)
    expect(layout.existed_before?("docs/specs/")).to be(true)
    expect(layout.existed_before?("app/docs/specs/001-x/spec.md")).to be(false)
    expect(layout.existed_before?("docs/never.md")).to be(false)
  end

  it "gives the current place: app/ first, then the root, then the one rename", :aggregate_failures do
    build(after_files: { ".github/workflows/app.yml" => "y\n" }, remove: [ ".github/workflows/ci.yml" ])
    expect(layout.current_place("docs/specs/001-x/spec.md")).to eq("app/docs/specs/001-x/spec.md")
    expect(layout.current_place("docs/north-star.md")).to eq("docs/north-star.md")
    expect(layout.current_place(".github/workflows/ci.yml")).to eq(".github/workflows/app.yml")
    expect(layout.current_place("docs/never.md")).to be_nil
  end

  it "has no current place for the renamed file when the new name is not tracked" do
    build(remove: [ ".github/workflows/ci.yml" ])
    expect(layout.current_place(".github/workflows/ci.yml")).to be_nil
  end

  it "names the basename the move renamed" do
    build
    expect(layout.renamed_basenames).to eq("ci.yml" => ".github/workflows/ci.yml")
  end

  it "reads the repository the sandbox holds even under a hook's GIT_DIR", :aggregate_failures do
    build
    saved = ENV.values_at("GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE")
    ENV["GIT_DIR"] = File.join(Dir.tmpdir, "no-such-repository")
    ENV["GIT_WORK_TREE"] = Dir.tmpdir
    ENV["GIT_INDEX_FILE"] = File.join(Dir.tmpdir, "no-such-index")
    expect(layout.tracked?("app/docs/specs/001-x/spec.md")).to be(true)
    expect(layout.existed_before?("docs/north-star.md")).to be(true)
  ensure
    ENV["GIT_DIR"], ENV["GIT_WORK_TREE"], ENV["GIT_INDEX_FILE"] = saved
  end

  describe ".move_sha" do
    it "reads the first line that is not a comment" do
      build
      sha = git!(dir, "rev-parse", "HEAD~1").strip
      expect(described_class.move_sha(dir, File.method(:read))).to eq(sha)
    end

    it "raises NoMoveCommit when .git-blame-ignore-revs is missing" do
      new_repo(dir)
      expect { described_class.move_sha(dir, File.method(:read)) }.to raise_error(PathReferences::NoMoveCommit, /\.git-blame-ignore-revs/)
    end

    it "raises NoMoveCommit when it names a commit the history lacks" do
      new_repo(dir, extra_files: { ".git-blame-ignore-revs" => "# the move\n0123456789abcdef0123456789abcdef01234567\n" })
      expect { described_class.move_sha(dir, File.method(:read)) }.to raise_error(PathReferences::NoMoveCommit, /0123456789abcdef/)
    end

    it "raises NoMoveCommit when it names no commit at all" do
      new_repo(dir, extra_files: { ".git-blame-ignore-revs" => "# only a comment\n" })
      expect { described_class.move_sha(dir, File.method(:read)) }.to raise_error(PathReferences::NoMoveCommit, /names no commit/)
    end
  end
end
