require "rails_helper"
require "open3"
require "yaml"

RSpec.describe "Worktree project configuration" do
  # `directory` is the folder the path is relative to: the app's, unless the file belongs to the repository's root.
  def git_ignored?(path, directory: Rails.root)
    _out, status = Open3.capture2e("git", "check-ignore", "-q", "--no-index", path, chdir: directory.to_s)
    status.success?
  end

  describe ".worktreeinclude" do
    # The file is at the repository root, where Claude Code and Orca read it, so its entries are repository-relative
    # paths under app/ (spec 095 decision 9).
    let(:entries) do
      RepositoryRoot.path(".worktreeinclude").readlines(chomp: true).map(&:strip).reject { |l| l.empty? || l.start_with?("#") }
    end

    it "lists exactly the secrets copied into new worktrees, as paths under app/" do
      expect(entries).to eq(%w[app/config/master.key app/tmp/local_secret.txt])
    end

    it "contains only literal, gitignored paths under app/", :aggregate_failures do
      entries.each do |entry|
        expect(entry).not_to match(/[*?\[\]!]/), "#{entry} must be a literal path (Orca rejects globs)"
        expect(entry).to start_with("app/")
        expect(git_ignored?(entry, directory: RepositoryRoot.dir)).to be(true), "#{entry} must be gitignored"
      end
    end
  end

  describe "orca.yaml" do
    let(:setup_script) { YAML.load_file(RepositoryRoot.path("orca.yaml")).dig("scripts", "setup") }

    it "runs bin/setup without starting a server or resetting data", :aggregate_failures do
      expect(setup_script).to include("bin/setup --skip-server")
      expect(setup_script).not_to include("--reset")
    end

    # Orca's environment carries the global mise Ruby, not .ruby-version's (#225), and no mise on the PATH (#268),
    # so it goes through script/worktree/with_mise, which finds mise and runs `mise exec --`.
    it "runs bin/setup through with_mise, so it uses the Ruby that .ruby-version names" do
      expect(setup_script).to include("script/worktree/with_mise bin/setup --skip-server")
    end

    # The app is in app/ and Orca runs the script at the worktree's root (spec 095 decision 9).
    it "runs it from app/", :aggregate_failures do
      expect(setup_script.strip).to eq("cd app && script/worktree/with_mise bin/setup --skip-server")
    end
  end

  describe "Claude Code worktree directory" do
    # Claude Code puts a `--worktree` checkout in `.claude/worktrees/` of the repository root, so the root's ignore
    # file carries the pattern (the transitional one of spec 095, which #481's keeps).
    it "is ignored by git where Claude Code puts it, the repository root", :aggregate_failures do
      expect(git_ignored?(".claude/worktrees/example/Gemfile", directory: RepositoryRoot.dir)).to be(true)
      expect(git_ignored?(".claude/worktrees/example/Gemfile")).to be(true)
    end

    it "is excluded from RuboCop" do
      require "rubocop"
      config = RuboCop::ConfigStore.new.for_dir(Rails.root.to_s)
      expect(config.file_to_exclude?(Rails.root.join(".claude/worktrees/example/app/models/thing.rb").to_s)).to be(true)
    end
  end

  # The repository root's ignore files (spec 096 decision 4 and 6, AC-2.10, AC-2.11).
  describe "the root .gitignore" do
    def root_ignored?(path) = git_ignored?(path, directory: RepositoryRoot.dir)

    it "ignores deploy/, the worktrees, local settings, .env and tool state", :aggregate_failures do
      %w[deploy/anything .claude/worktrees/x/Gemfile .claude/settings.local.json .env .superpowers/x .sdd/x].each do |path|
        expect(root_ignored?(path)).to be(true), "#{path} must be ignored at the root"
      end
    end

    # The transitional block (removed once the maintainer's checkout has moved): without it an unmoved checkout's
    # secrets sit untracked at the root, one `git add -A` from being committed there.
    it "still ignores the leftovers of an unmoved checkout", :aggregate_failures do
      %w[config/master.key storage/x.sqlite3 tmp/local_secret.txt].each do |path|
        expect(root_ignored?(path)).to be(true), "#{path} must be ignored at the root"
      end
    end
  end

  describe "the root .dockerignore" do
    let(:entries) do
      RepositoryRoot.path(".dockerignore").readlines(chomp: true).map(&:strip).reject { |l| l.empty? || l.start_with?("#") }
    end

    it "lists deploy/, .git/, .claude/, .env*, the app's and the leftovers' secret paths", :aggregate_failures do
      %w[deploy/ .git/ .claude/ .env* app/config/master.key app/config/credentials/*.key app/.env* app/.kamal/
         app/storage/ app/log/ app/tmp/ config/*.key tmp/ storage/ log/].each do |entry|
        expect(entries).to include(entry)
      end
    end
  end

  describe "YARD (spec 054)" do
    it "ignores the generated site and its cache (AC-3.1)", :aggregate_failures do
      expect(git_ignored?("doc/index.html")).to be(true)
      expect(git_ignored?(".yardoc/checksums")).to be(true)
    end

    # A fresh process, not this one: the suite's own process may have loaded YARD for other examples (spec 056's
    # comment ratchet requires it in-process), and AC-3.7 is about what booting the app loads.
    it "keeps the extension and YARD out of the app's boot (AC-3.7)", :aggregate_failures do
      out, err, status = Open3.capture3({ "RAILS_ENV" => "test" }, Rails.root.join("bin/rails").to_s, "runner", "print defined?(YARD).inspect",
        chdir: Rails.root.to_s)

      expect(Rails.autoloaders.main.dirs).not_to include(a_string_starting_with(Rails.root.join("script").to_s))
      expect(status.exitstatus).to eq(0), "the boot failed: #{err}"
      expect(out).to eq("nil"), "booting the app loaded YARD (defined?(YARD) is #{out})"
    end

    it "is a development-only gem that nothing requires, which the image's bundle leaves out (AC-3.4, AC-3.5)", :aggregate_failures do
      yard = Bundler.definition.dependencies.find { it.name == "yard" }

      expect(yard.groups).to eq([ :development ])
      expect(yard.autorequire).to eq([])
      expect(Rails.root.join("Dockerfile").read).to include('BUNDLE_WITHOUT="development"')
    end
  end
end
