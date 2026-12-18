require "rails_helper"
require "tmpdir"

RSpec.describe GitSandbox, :git_sandbox do
  let(:dir) { File.realpath(Dir.mktmpdir) }

  after { FileUtils.remove_entry(dir) }

  # A commit can start automatic maintenance in a detached process that outlives it and holds
  # .git/objects/maintenance.lock; removing the sandbox then races that process (ENOENT on CI, 2026-10-08).
  it "switches off automatic maintenance in sandbox repositories" do
    expect(git!(new_repo(File.join(dir, "main")), "config", "--get", "maintenance.auto")).to eq("false\n")
  end

  describe "#new_repo with app: true" do
    it "places .worktreeinclude at the root and the app under app/ (spec 095 decision 11)", :aggregate_failures do
      repo = new_repo(File.join(dir, "main"), app: true, extra_files: { "docs/a.md" => "x\n" })

      expect(File.directory?(File.join(repo, "app/tmp"))).to be(true)
      expect(File.file?(File.join(repo, "app/.gitignore"))).to be(true)
      expect(File.file?(File.join(repo, "docs/a.md"))).to be(true)
      expect(File.read(File.join(repo, ".worktreeinclude")).lines.map(&:chomp))
        .to eq(%w[app/config/master.key app/tmp/local_secret.txt])
      expect(File.exist?(File.join(repo, ".gitignore"))).to be(false)
      expect(git!(repo, "ls-files").lines.map(&:chomp)).to include(".worktreeinclude", "app/.gitignore", "app/tmp/.keep")
    end
  end
end
