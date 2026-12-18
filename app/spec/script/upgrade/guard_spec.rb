require "rails_helper"
require "open3"
require "rbconfig"
require Rails.root.join("script/upgrade/guard").to_s

RSpec.describe Upgrade::Guard, :git_sandbox, :upgrade do
  let(:dir) { upgrade_dir }
  let(:actions) { { "GITHUB_ACTIONS" => "true", "GITHUB_REF_TYPE" => "branch" } }
  let(:first) { "db/migrate/20261001000001_create_a.rb" }
  let(:second) { "db/migrate/20261001000002_create_b.rb" }

  def guard = described_class.new(Upgrade::Release.new(dir, env: actions), root: dir).call

  def release_with_two_migrations
    build_history(dir, "v0.2.0" => { first => "class CreateA; end\n", second => "class CreateB; end\n" })
  end

  it "passes when every released migration is unchanged and a new one was added (AC-8.1)" do
    release_with_two_migrations
    File.write(File.join(dir, "db/migrate/20261002000001_create_c.rb"), "class CreateC; end\n")
    expect(guard).to be_ok
  end

  it "fails naming an edited migration and saying a new migration is the fix (AC-8.2)", :aggregate_failures do
    release_with_two_migrations
    File.write(File.join(dir, first), "class CreateA; def change; end; end\n")
    result = guard
    expect(result).not_to be_ok
    expect(result.lines.join("\n")).to include(first, "v0.2.0", "never edited or deleted", "new migration")
  end

  it "fails naming a deleted migration (AC-8.2)" do
    release_with_two_migrations
    File.delete(File.join(dir, second))
    expect(guard.lines.join("\n")).to include("#{second} was deleted or renamed since v0.2.0")
  end

  it "fails naming a renamed migration (AC-8.2)" do
    release_with_two_migrations
    git!(dir, "mv", second, "db/migrate/20261001000003_create_b.rb")
    git!(dir, "commit", "-q", "-m", "rename")
    expect(guard.lines.join("\n")).to include("#{second} was deleted or renamed")
  end

  context "with a prices migration released (spec 081 AC-6.7)" do
    let(:prices) { "db/prices_migrate/20261113100001_x.rb" }

    before { build_history(dir, "v0.2.0" => { first => "a\n", prices => "class X; end\n" }) }

    it "fails naming an edited prices migration", :aggregate_failures do
      File.write(File.join(dir, prices), "edited\n")
      expect(guard).not_to be_ok
      expect(guard.lines.join("\n")).to include("#{prices} was edited since v0.2.0")
    end

    it "fails naming a deleted prices migration" do
      File.delete(File.join(dir, prices))
      expect(guard.lines.join("\n")).to include("#{prices} was deleted or renamed since v0.2.0")
    end
  end

  it "says the code under test is behind the release when a branch lacks a released migration (AC-8.4)", :aggregate_failures do
    build_history(dir, "v0.1.0" => { first => "a\n" }, "v0.2.0" => { second => "b\n" })
    git!(dir, "checkout", "-q", "v0.1.0")
    result = guard
    expect(result).not_to be_ok
    expect(result.lines.join("\n")).to include("the code under test is behind v0.2.0", second)
  end

  it "passes with a line saying there is no previous release when no tag is stable (AC-8.5)", :aggregate_failures do
    build_history(dir, "v0.1.0-rc.1" => { first => "a\n" })
    expect(guard).to be_ok
    expect(guard.lines.join).to include("no previous release")
  end

  it "fails saying to fetch tags when the checkout has a remote and no tags (AC-8.5)", :aggregate_failures do
    build_history(dir, "work" => { first => "a\n" })
    git!(dir, "remote", "add", "origin", "https://example.invalid/wyrmshoard.git")
    expect(guard).not_to be_ok
    expect(guard.lines.join).to match(/fetch/i)
  end

  it "fails with a message, not a backtrace, when the ref names no release (AC-8.1, Error Scenarios)", :aggregate_failures do
    release_with_two_migrations
    guard = described_class.new(Upgrade::Release.new(dir, env: { "GITHUB_ACTIONS" => "true", "GITHUB_REF_TYPE" => "tag", "GITHUB_REF_NAME" => "nightly" }), root: dir)
    expect(guard.call).not_to be_ok
  end

  it "runs as a script: prints the lines and exits non-zero on a failure (AC-8.1)", :aggregate_failures do
    release_with_two_migrations
    File.write(File.join(dir, first), "edited\n")
    out, _err, status = Open3.capture3({ "GITHUB_ACTIONS" => "true", "GITHUB_REF_TYPE" => "branch", "GITHUB_REF_NAME" => "main" }, RbConfig.ruby, Rails.root.join("script/upgrade/guard.rb").to_s, chdir: dir)
    expect(status.exitstatus).to eq(1)
    expect(out).to include(first)
  end

  # Spec 095 decision 11, AC-4.2: the move puts the app in app/ and the guard runs from there against a tag that may
  # hold the migrations at the repository root. The names it prints are app-relative.
  context "when the app has moved into app/" do
    let(:prices) { "db/prices_migrate/20261113100001_x.rb" }

    def app = File.join(dir, "app")

    def app_guard = described_class.new(Upgrade::Release.new(app, env: actions), root: app).call

    # The move commit: everything the tag holds goes under app/.
    def move_into_app
      FileUtils.mkdir_p(File.join(dir, "new"))
      Dir.children(dir).reject { %w[.git new].include?(it) }.each { git!(dir, "mv", it, "new/#{it}") }
      git!(dir, "mv", "new", "app")
      git!(dir, "commit", "-q", "-m", "move")
    end

    context "with a tag in the old layout" do
      before do
        build_history(dir, "v0.2.0" => { "Gemfile" => "", first => "class CreateA; end\n", second => "class CreateB; end\n",
                                         prices => "class X; end\n" })
        move_into_app
      end

      it "counts the tag's migrations and passes when the move changed none", :aggregate_failures do
        result = app_guard
        expect(result).to be_ok
        expect(result.lines).to eq([ "v0.2.0: its 3 migrations are unchanged" ])
      end

      it "fails naming the app-relative path of an edited migration", :aggregate_failures do
        File.write(File.join(app, first), "edited\n")
        result = app_guard
        expect(result).not_to be_ok
        expect(result.lines).to include("#{first} was edited since v0.2.0.")
      end

      it "fails naming the app-relative path of a deleted one, and of a deleted prices one", :aggregate_failures do
        File.delete(File.join(app, second))
        File.delete(File.join(app, prices))
        expect(app_guard.lines).to include("#{second} was deleted or renamed since v0.2.0.",
                                           "#{prices} was deleted or renamed since v0.2.0.")
      end
    end

    context "with a tag in the new layout" do
      before do
        build_history(dir, "v0.3.0" => { "app/Gemfile" => "", "app/#{first}" => "class CreateA; end\n",
                                         "app/#{prices}" => "class X; end\n" })
      end

      it "counts the tag's migrations and passes when nothing changed", :aggregate_failures do
        expect(app_guard).to be_ok
        expect(app_guard.lines).to eq([ "v0.3.0: its 2 migrations are unchanged" ])
      end

      it "fails naming an edited and a deleted migration", :aggregate_failures do
        File.write(File.join(app, first), "edited\n")
        File.delete(File.join(app, prices))
        expect(app_guard.lines).to include("#{first} was edited since v0.3.0.", "#{prices} was deleted or renamed since v0.3.0.")
      end
    end
  end
end
