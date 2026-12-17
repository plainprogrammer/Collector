require "rails_helper"
require "open3"
require "tmpdir"

# The pre-commit hook in .claude/settings.json (a PreToolUse command on Bash): before a `git commit` it runs
# RuboCop on the Ruby files being committed and Brakeman. Spec 095 decision 5: once the app is in `app/` the session's
# folder (CLAUDE_PROJECT_DIR) is `app/`, so `git diff --name-only` must print paths relative to it (`--relative`)
# or `bin/rubocop` is handed `app/lib/x.rb` from inside `app/` and finds no such file.
# Each example runs the real command text against a sandbox repository whose bin/rubocop and bin/brakeman are stubs.
RSpec.describe "The pre-commit hook in .claude/settings.json", :git_sandbox, skip: ("jq is not installed" unless system("command -v jq >/dev/null 2>&1")), type: :model do
  let(:dir) { File.realpath(Dir.mktmpdir("pre_commit")) }
  let(:record) { File.join(dir, "rubocop-args") }

  after { FileUtils.remove_entry(dir) }

  def command
    settings = JSON.parse(Rails.root.join(".claude/settings.json").read)
    settings.fetch("hooks").fetch("PreToolUse").flat_map { it["hooks"] }.map { it["command"] }
            .find { it.include?("Pre-commit: RuboCop offenses") }
  end

  # A repository with stub tools in +project+ (the repository's root, or its app/), and +path+ staged.
  def repository(app:, path:)
    repo = File.join(dir, "repo")
    new_repo(repo, app: app)
    project = app ? File.join(repo, "app") : repo
    stub("#{project}/bin/rubocop", %(for a in "$@"; do echo "$a" >> '#{record}'; done\nexit "${RUBOCOP_EXIT:-0}"))
    stub("#{project}/bin/brakeman", "exit 0")
    FileUtils.mkdir_p(File.dirname(File.join(repo, path)))
    File.write(File.join(repo, path), "x = 1\n")
    git!(repo, "add", path)
    project
  end

  def stub(path, body)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, "#!/bin/sh\n#{body}\n")
    File.chmod(0o755, path)
  end

  def run_hook(project, tool_command = "git commit -m x", rubocop_exit: "0")
    input = JSON.generate("tool_input" => { "command" => tool_command })
    env = GitSandbox::ENV_OVERRIDES.merge("CLAUDE_PROJECT_DIR" => project, "RUBOCOP_EXIT" => rubocop_exit)
    _out, err, status = Open3.capture3(env, "bash", "-c", command, stdin_data: input, chdir: project)
    [ err, status.exitstatus ]
  end

  def rubocop_arguments = File.exist?(record) ? File.readlines(record, chomp: true) : []

  it "hands bin/rubocop the staged Ruby file, relative to the project folder, in the old layout", :aggregate_failures do
    project = repository(app: false, path: "lib/x.rb")

    _err, status = run_hook(project)
    expect(status).to eq(0)
    expect(rubocop_arguments).to end_with("lib/x.rb")
  end

  it "hands bin/rubocop the same relative path from app/ in the new layout", :aggregate_failures do
    project = repository(app: true, path: "app/lib/x.rb")

    _err, status = run_hook(project)
    expect(status).to eq(0)
    expect(rubocop_arguments).to end_with("lib/x.rb")
    expect(rubocop_arguments).not_to include("app/lib/x.rb")
  end

  it "does nothing for a command that is no commit", :aggregate_failures do
    project = repository(app: false, path: "lib/x.rb")

    _err, status = run_hook(project, "git status")
    expect(status).to eq(0)
    expect(rubocop_arguments).to eq([])
  end

  it "blocks the commit when RuboCop reports an offense", :aggregate_failures do
    project = repository(app: true, path: "app/lib/x.rb")

    err, status = run_hook(project, rubocop_exit: "1")
    expect(err).to include("Pre-commit: RuboCop offenses in files being committed")
    expect(status).to eq(2)
  end
end
