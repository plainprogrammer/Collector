require "rails_helper"
require "tmpdir"
require Rails.root.join("script/old_name/check").to_s

# Spec 092 FR-9: the application's old name can't return to the code, the configuration or the agent's instructions.
# Each form and each kind that stays is proved on injected text; the last examples judge the real tree.
RSpec.describe OldName::Check, type: :model do # rubocop:disable RSpec/SpecFilePathFormat -- the file is script/old_name/check.rb
  let(:root) { Pathname(Dir.mktmpdir) }

  after { FileUtils.remove_entry(root) }

  def judge(path, text) = OldName.judge_text(path, text)

  {
    "the module" => "module Collector",
    "a constant" => "Collector::BuildFacts.read",
    "the name in a title" => 'content_for :title, "Search · Collector"',
    "a pattern's anchor" => '%r{\ACollector/}',
    "a setting" => 'ENV["COLLECTOR_HTTPS"]',
    "the command" => 'bin/rails "collector:user[EMAIL]"',
    "the rake namespace" => "namespace :collector do",
    "an image tag" => "docker build -t collector:smoke .",
    "the container" => "docker run --name collector collector:local",
    "the service" => "service: collector",
    "the volume" => "collector_storage:/rails/storage",
    "the session cookie" => "_collector_session",
    "the rake spec" => "spec/tasks/collector_rake_spec.rb",
    "the rake file" => "lib/tasks/collector.rake",
    "a backup" => "collector-backup-20261021T142100Z.tar.gz",
    "a restore temporary" => "collector-restore.partial",
    "a hyphenated developer name" => "~/.local/share/collector-dev-https",
    "the cleanup's agent" => "collector-ghcr-cleanup (+https://example.invalid)",
    "a logo" => "collector-mark.svg",
    "the skill" => ".claude/skills/collector-design-system/SKILL.md",
    "the image" => "ghcr.io/plainprogrammer/collector:0.3.0",
    "the repository" => "https://github.com/plainprogrammer/Collector",
    "the package" => "packages/container/collector/versions",
    "a checkout" => "https://example.invalid/collector.git",
    "a directory" => 'stylesheet_link_tag "collector/tokens"',
    "a trailing directory" => "PATTERNS = %w[app/assets/stylesheets/collector]",
    "a font's URL" => 'url("/collector/fraunces.woff2")',
    "the database comment" => "/*application='Collector'*/"
  }.each do |form, text|
    it "finds #{form} (AC-7.2)" do
      expect(judge("app/models/example.rb", "x = 1\n#{text}\n").map(&:line).uniq).to eq([ 2 ]) # a line may hold two forms
    end
  end

  {
    "the collector line" => "collector_number, collector_text, collector_line, MTG::CollectorLine, collectorText, collector-line",
    "the card's labels" => "Collector number, Collector numbers, Collector lines, Collector strip",
    "the strip's key" => 'STRIPS.collector, text.collector, "collector.png", %w[name collector], collector: { top: 1 }',
    "the person" => "a collector, the collector's lots, collector?, let(:collector), sign_in_as(collector)",
    "Rails' class" => "ActionController::MimeResponds::Collector",
    "the export identifier" => '"format": "collector-export", "$id": "urn:collector:export-format:v4", collector-export-2026-11-14.json'
  }.each do |kind, text|
    it "passes #{kind} (AC-7.3)" do
      expect(judge("app/models/example.rb", text)).to be_empty
    end
  end

  it "finds a person's name or the card set's name outside its excluded place (AC-7.3)", :aggregate_failures do
    expect(judge("spec/factories/other.rb", 'name { "Collector #{n}" }')).not_to be_empty
    expect(judge("spec/system/other_spec.rb", "Commander Collector Showcase Extras")).not_to be_empty
  end

  it "finds a path that is a form, and passes the collector line's files (AC-7.4)", :aggregate_failures do
    expect(OldName.judge_path("lib/collector/backup.rb")).not_to be_empty
    expect(OldName.judge_path("app/assets/images/wyrms_hoard/collector-mark.svg")).not_to be_empty
    expect(OldName.judge_path("app/models/mtg/collector_line.rb")).to be_empty
  end

  it "judges a binary file by its path only" do
    root.join("app").mkpath
    root.join("app/collector-mark.png").binwrite("\x89PNG\x00Collector".b)
    root.join("app/ok.png").binwrite("\x89PNG\x00Collector".b)
    found = described_class.new(root, files: %w[app/collector-mark.png app/ok.png], exclusions: []).call
    expect(found.map(&:path)).to eq(%w[app/collector-mark.png])
  end

  it "fails on an exclusion whose path or pattern no longer matches anything (AC-7.5)", :aggregate_failures do
    root.join("spec").mkpath
    root.join("spec/kept.rb").write("COLLECTOR_CURRENCY\n")
    exclusions = [
      OldName::Exclusion.new(path: "spec/gone.rb", pattern: nil, reason: "r"),
      OldName::Exclusion.new(path: "spec/kept.rb", pattern: /collector-backup/, reason: "r")
    ]
    found = described_class.new(root, files: %w[spec/kept.rb], exclusions:).call
    expect(found.map(&:form)).to include("a stale exclusion: spec/gone.rb", "a stale exclusion: spec/kept.rb")
  end

  it "excuses only the forms an exclusion's pattern covers, not every form on its line (decision 11)", :aggregate_failures do
    root.join("spec").mkpath
    root.join("spec/kept.rb").write(%(OLD = "collector-backup-1"\nBOTH = "collector-backup-1 COLLECTOR_X"\n))
    exclusions = [ OldName::Exclusion.new(path: "spec/kept.rb", pattern: /collector-backup/, reason: "r") ]
    found = described_class.new(root, files: %w[spec/kept.rb], exclusions:).call
    expect(found.map(&:line)).to eq([ 2 ])
    expect(found.map(&:form)).to eq([ "an environment variable" ])
  end

  it "reads an excluded line with non-ASCII text whatever the locale's encoding (decision 11)" do
    root.join("spec").mkpath
    root.join("spec/kept.rb").write("# Wyrm’s Hoard — collector-backup\n", encoding: "UTF-8")
    exclusions = [ OldName::Exclusion.new(path: "spec/kept.rb", pattern: /collector-backup/, reason: "r") ]
    previous = Encoding.default_external
    Encoding.default_external = Encoding::US_ASCII # what LC_ALL=C gives Ruby
    found = described_class.new(root, files: %w[spec/kept.rb], exclusions:).call
    expect(found).to be_empty
  ensure
    Encoding.default_external = previous if previous
  end

  it "reads the agent's instructions and no other document (AC-7.6)", :aggregate_failures do
    %w[CLAUDE.md .claude/CLAUDE.md .claude/rules/testing.md .claude/skills/wyrms-hoard-design-system/SKILL.md app/models/x.rb compose.yaml].each do |path|
      expect(OldName.read?(path)).to be(true), path
    end
    %w[README.md docs/architecture/catalog-core.md .claude/memory/foundation.md .claude/integrations.md spikes/x.rb .kamal/hooks/x].each do |path|
      expect(OldName.read?(path)).to be(false), path
    end
  end

  describe "the repository root's files (spec 095 decision 11)", :git_sandbox do
    let(:repo) { Pathname(new_repo(root.to_s, app: true, extra_files: extra)) }
    let(:extra) { {} }

    def root_check = described_class.new(repo, directories: OldName::ROOT_DIRECTORIES, loose_files: OldName::ROOT_FILES, exclusions: [])

    context "with the old name in a root workflow" do
      let(:extra) { { ".github/workflows/app.yml" => "name: Collector\n" } }

      it "fails the whole check and names the file" do
        found = OldName.check_all(repo.join("app"), repo, exclusions: [])
        expect(found.map(&:to_s)).to eq([ ".github/workflows/app.yml:1: the capitalised name" ])
      end
    end

    {
      ".githooks/post-checkout" => ".githooks/post-checkout",
      "orca.yaml" => "orca.yaml",
      ".worktreeinclude" => ".worktreeinclude",
      "AGENTS.md" => "AGENTS.md",
      "CLAUDE.md" => "CLAUDE.md"
    }.each do |path, name|
      context "with the old name in #{path}" do
        let(:extra) { { path => "COLLECTOR_HTTPS=1\n" } }

        it "finds it and names the file" do
          expect(root_check.call.map(&:path)).to eq([ name ])
        end
      end
    end

    # The root's agent instructions are read like the app's (spec 096 FR-1, AC-1.7): a session started at the root takes
    # them as its instructions, so the old name stays out of them as it stays out of app/CLAUDE.md.
    it "passes when the root's AGENTS.md and CLAUDE.md are clean", :aggregate_failures do
      repo.join("AGENTS.md").write("# Agents\nA collector adds cards. Collector numbers stay.\n")
      repo.join("CLAUDE.md").write("@AGENTS.md\n")
      system("git", "-C", repo.to_s, "add", ".", exception: true)
      expect(OldName::ROOT_FILES).to include("AGENTS.md", "CLAUDE.md")
      expect(root_check.call).to be_empty
    end

    it "judges a root file the app's own check doesn't read", :aggregate_failures do
      repo.join("orca.yaml").write("name: Collector\n")
      system("git", "-C", repo.to_s, "add", ".", exception: true)
      expect(described_class.new(repo.join("app"), exclusions: []).call).to be_empty
      expect(root_check.call.map(&:path)).to eq([ "orca.yaml" ])
    end

    it "passes when no root file holds the old name", :aggregate_failures do
      expect(root_check.call).to be_empty
      expect(OldName.check_all(repo.join("app"), repo, exclusions: [])).to be_empty
    end

    # The command `bin/ci` runs, from app/: the main block must run the second pass too, or the check goes inert for the
    # root's files again with every other example here still green (spec 095 decision 17, AC-4.4). The app's own
    # written exclusions are stale in a sandbox and fail the run as well, so the example asserts the root file is named.
    context "when the script is run as a command from app/" do
      let(:extra) { { ".github/workflows/app.yml" => "name: Collector\n" } }

      it "exits 1 and names the root workflow" do
        _out, err, status = Open3.capture3(GitSandbox::ENV_OVERRIDES, "ruby", Rails.root.join("script/old_name/check.rb").to_s,
          chdir: repo.join("app").to_s)

        expect([ status.exitstatus, err ]).to match([ 1, a_string_including(".github/workflows/app.yml:1: the capitalised name") ])
      end
    end

    it "still fails a stale exclusion of the app's check" do
      stale = [ OldName::Exclusion.new(path: "spec/gone.rb", pattern: nil, reason: "r") ]
      found = OldName.check_all(repo.join("app"), repo, exclusions: stale)
      expect(found.map(&:form)).to eq([ "a stale exclusion: spec/gone.rb" ])
    end

    it "reads a root path through the root's lists and an app path through the app's", :aggregate_failures do
      expect(OldName.read?(".github/workflows/app.yml", OldName::ROOT_DIRECTORIES, OldName::ROOT_FILES)).to be(true)
      expect(OldName.read?("orca.yaml", OldName::ROOT_DIRECTORIES, OldName::ROOT_FILES)).to be(true)
      expect(OldName.read?("app/models/x.rb", OldName::ROOT_DIRECTORIES, OldName::ROOT_FILES)).to be(false)
      expect(OldName.read?("orca.yaml")).to be(false)
      expect(OldName.read?(".github/workflows/app.yml")).to be(false)
    end
  end

  # Spec 100 (issue #515): the site holds agent instructions of its own and the pages a visitor reads, so its tracked files
  # are read with the root's, with no exclusion.
  describe "the site's files (spec 100)", :git_sandbox do
    let(:repo) { Pathname(new_repo(root.to_s, app: true, extra_files: extra)) }
    let(:extra) { {} }

    def whole_check = OldName.check_all(repo.join("app"), repo, exclusions: [])

    {
      "a page" => "site/index.md",
      "an instruction file" => "site/AGENTS.md",
      "the file that imports it" => "site/CLAUDE.md",
      "the layout" => "site/_layouts/default.html",
      "the stylesheet" => "site/assets/site.css"
    }.each do |kind, path|
      context "with the old name in #{kind}" do
        let(:extra) { { path => "x\nCOLLECTOR_HTTPS=1\n" } }

        it "finds it and names the file, the line and the form (AC-1.1)" do
          expect(whole_check.map(&:to_s)).to eq([ "#{path}:2: an environment variable" ])
        end
      end
    end

    context "with a site path that is a form of the old name" do
      let(:extra) { { "site/collector-mark.svg" => "<svg/>\n" } }

      it "finds the path (AC-1.2)" do
        expect(whole_check.map(&:to_s)).to eq([ "site/collector-mark.svg: a hyphenated name in the path" ])
      end
    end

    context "with only what decision 10 keeps" do
      let(:extra) { { "site/index.md" => "A collector adds cards by collector number; the export is collector-export.\n" } }

      it "passes (AC-1.3)" do
        expect(whole_check).to be_empty
      end
    end

    context "with the form an app exclusion excuses, in the app and in the site" do
      let(:extra) { { "app/spec/kept.rb" => "collector-backup-1\n", "site/spec/kept.rb" => "collector-backup-1\n" } }

      it "excuses it in the app only and raises no stale exclusion (AC-1.4)" do
        exclusions = [ OldName::Exclusion.new(path: "spec/kept.rb", pattern: /collector-backup/, reason: "r") ]
        found = OldName.check_all(repo.join("app"), repo, exclusions:)
        expect(found.map(&:to_s)).to eq([ "site/spec/kept.rb:1: a hyphenated name" ])
      end
    end

    it "reads a site path through the second pass's lists and through no other (AC-1.5)", :aggregate_failures do
      %w[site/index.md site/AGENTS.md site/_layouts/default.html site/assets/site.css].each do |path|
        expect(OldName.read?(path, OldName::ROOT_DIRECTORIES, OldName::ROOT_FILES)).to be(true), path
        expect(OldName.read?(path)).to be(false), path
      end
      %w[mobile/x.rb README.md docs/roadmap.md].each do |path|
        expect(OldName.read?(path, OldName::ROOT_DIRECTORIES, OldName::ROOT_FILES)).to be(false), path
      end
    end

    context "when the script is run as a command from app/ with the old name in a page" do
      let(:extra) { { "site/index.md" => "COLLECTOR_HTTPS=1\n" } }

      it "exits 1, names the page and says the site has no exclusion (AC-1.6, AC-1.7)", :aggregate_failures do
        _out, err, status = Open3.capture3(GitSandbox::ENV_OVERRIDES, "ruby", Rails.root.join("script/old_name/check.rb").to_s,
          chdir: repo.join("app").to_s)

        expect(status.exitstatus).to eq(1)
        expect(err).to include("site/index.md:1: an environment variable", "no exclusion")
      end
    end
  end

  describe ".advice (spec 100 AC-1.7)" do
    let(:app_finding) { OldName::Finding.new(path: "app/x.rb", line: 1, form: "the capitalised name") }
    let(:root_finding) { OldName::Finding.new(path: "site/index.md", line: 1, form: "the capitalised name") }

    it "keeps the exclusion sentence for a finding in the app, and says nothing of the root", :aggregate_failures do
      advice = OldName.advice({ app: [ app_finding ], root: [] })
      expect(advice).to eq("Use the new name (spec 092 decision 2), or, where the old one must stay, add an exclusion with its reason in script/old_name/check.rb.")
    end

    it "says a root or site file has no exclusion and offers none", :aggregate_failures do
      advice = OldName.advice({ app: [], root: [ root_finding ] })
      expect(advice).to include("Use the new name (spec 092 decision 2)", "no exclusion", "ask the maintainer")
      expect(advice).not_to include("add an exclusion")
    end

    it "gives both sentences when both passes found something" do
      expect(OldName.advice({ app: [ app_finding ], root: [ root_finding ] })).to include("add an exclusion with its reason", "no exclusion")
    end
  end

  it "finds nothing in the real repository root's files either" do
    root = RepositoryRoot.dir
    found = described_class.new(root, directories: OldName::ROOT_DIRECTORIES, loose_files: OldName::ROOT_FILES, exclusions: []).call
    expect(found.map(&:to_s)).to eq([])
  end

  it "finds nothing in the real tree (AC-7.1)" do
    found = described_class.new(Rails.root).call
    expect(found.map(&:to_s)).to eq([])
  end

  it "finds a form added to CLAUDE.md (AC-7.7)" do
    text = Rails.root.join("CLAUDE.md").read + "\nSet COLLECTOR_HTTPS.\n"
    expect(judge("CLAUDE.md", text).map(&:form)).to include("an environment variable")
  end
end
