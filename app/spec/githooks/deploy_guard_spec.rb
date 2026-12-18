require "rails_helper"
require "tmpdir"

# Drives the real .githooks/deploy-guard, pre-commit and pre-push in sandbox repositories (spec 096 decision 5): the
# scripts are copied into a temporary repository (or, for the guard alone, run by path from inside one), so nothing here
# stages anything under deploy/ in this repository. The `root.yml` and `modes` examples read this repository's own root.
RSpec.describe "deploy/ guard", :aggregate_failures, :git_sandbox do # rubocop:disable RSpec/DescribeClass -- drives the repository's Git hook scripts, not a class
  let(:dir) { File.realpath(Dir.mktmpdir) }
  let(:repo) { make_repo("main") }
  let(:plain) { new_repo(File.join(dir, "plain")) }

  after { FileUtils.remove_entry(dir) }

  def guard_files
    @guard_files ||= %w[deploy-guard pre-commit pre-push].to_h { |name| [ ".githooks/#{name}", RepositoryRoot.path(".githooks/#{name}").read ] }
  end

  def guard_script = RepositoryRoot.path(".githooks/deploy-guard").to_s

  def origin = File.join(dir, "origin.git")

  def zero_sha = "0" * 40

  # A sandbox repository with the three real scripts committed (the way a worker's checkout has them) and the hooks path set.
  def make_repo(name)
    new_repo(File.join(dir, name), extra_files: guard_files).tap do |path|
      guard_files.each_key { |file| File.chmod(0o755, File.join(path, file)) }
      git!(path, "add", ".")
      git!(path, "commit", "-q", "-m", "hooks", "--no-verify")
      git!(path, "config", "core.hooksPath", ".githooks")
    end
  end

  # A repository with the hooks in place before its first commit, which doesn't exist yet.
  def fresh_repo
    File.join(dir, "fresh").tap do |path|
      FileUtils.mkdir_p(path)
      git!(path, "init", "-q", "-b", "main")
      guard_files.each do |file, body|
        write(path, file, body)
        File.chmod(0o755, File.join(path, file))
      end
      git!(path, "config", "core.hooksPath", ".githooks")
    end
  end

  def write(path, file, body = "x")
    FileUtils.mkdir_p(File.dirname(File.join(path, file)))
    File.write(File.join(path, file), body)
  end

  def force_add(path, file, body = "x")
    write(path, file, body)
    git!(path, "add", "-f", "--", file)
  end

  def run_script(script, path, *args, env: {}, stdin: "", chdir: path)
    Open3.capture3(GitSandbox::ENV_OVERRIDES.merge(env), script.to_s, *args, stdin_data: stdin, chdir: chdir)
  end

  def guard(path, *args, **options) = run_script(guard_script, path, *args, **options)

  def hook(path, name, *args, **options) = run_script(File.join(path, ".githooks", name), path, *args, **options)

  def head(path) = git!(path, "rev-parse", "HEAD").strip

  def commit_count(path) = git!(path, "rev-list", "--count", "HEAD").strip.to_i

  # A new branch from main with one commit (unchecked: a sandbox commits what it likes); returns the commit's sha.
  def commit_on_branch(path, branch, file, force: false)
    git!(path, "switch", "-q", "-c", branch, "main")
    write(path, file)
    git!(path, "add", *("-f" if force), "--", file)
    git!(path, "commit", "-q", "-m", "on #{branch}", "--no-verify")
    head(path)
  end

  # The repository with an `origin` that main was pushed to, so refs/remotes/origin/main exists and the first commit
  # isn't "new" to a `--not --remotes` range (it would be listed, and refused as a root commit).
  def pushed
    @pushed ||= repo.tap do |path|
      git!(dir, "init", "-q", "--bare", "-b", "main", origin)
      git!(path, "remote", "add", "origin", origin)
      git!(path, "push", "-q", "--no-verify", "origin", "main")
    end
  end

  def ref_line(local_ref, local_sha, remote_ref, remote_sha) = "#{local_ref} #{local_sha} #{remote_ref} #{remote_sha}\n"

  def new_branch(branch, sha) = ref_line("refs/heads/#{branch}", sha, "refs/heads/#{branch}", zero_sha)

  def existing_branch(branch, sha, remote_sha) = ref_line("refs/heads/#{branch}", sha, "refs/heads/#{branch}", remote_sha)

  # Runs the real pre-push hook with Git's lines on standard input.
  def push_hook(lines) = hook(pushed, "pre-push", "origin", origin, stdin: Array(lines).join)

  # A passing run says nothing: no output on either stream, exit status 0.
  def expect_clean(result)
    out, err, status = result
    expect([ out, err, status.exitstatus ]).to eq([ "", "", 0 ])
  end

  def expect_refused(result, *named)
    _out, err, status = result
    expect(status).not_to be_success
    named.each { |text| expect(err).to include(text) }
  end

  describe "the pre-commit hook" do
    it "pre-commit: lets an ordinary file through (first commit and later)" do
      path = fresh_repo
      write(path, "a.txt")
      git!(path, "add", "a.txt")
      first = git(path, "commit", "-q", "-m", "first")
      write(path, "a.txt", "y")
      git!(path, "add", "a.txt")
      second = git(path, "commit", "-q", "-m", "second")

      expect_clean(first)
      expect_clean(second)
    end

    it "pre-commit: refuses a force-added file under deploy/" do
      force_add(repo, "deploy/x")
      result = git(repo, "commit", "-q", "-m", "ops")

      expect_refused(result, "deploy/x")
      expect(commit_count(repo)).to eq(2)
    end

    it "pre-commit: refuses under commit -a, commit <path> and --amend" do
      forms = {
        "commit -a" => [ "commit", "-q", "-a", "-m", "m" ],
        "commit <path>" => [ "commit", "-q", "-m", "m", "deploy/x" ],
        "commit --amend" => [ "commit", "-q", "--amend", "--no-edit" ]
      }
      forms.each do |name, args|
        path = make_repo(name.tr(" <>-", "_"))
        write(path, ".gitignore", "/changed\n")
        force_add(path, "deploy/x")
        before = head(path)
        result = git(path, *args)

        expect_refused(result, "deploy/x")
        expect([ name, head(path) ]).to eq([ name, before ])
      end
    end

    it "pre-commit: a path-limited commit of another file succeeds and leaves deploy/x out" do
      force_add(repo, "deploy/x")
      write(repo, ".gitignore", "/changed\n")
      _out, _err, status = git(repo, "commit", "-q", "-m", "m", ".gitignore")
      stat = git!(repo, "show", "--stat", "--format=", "HEAD")

      expect(status).to be_success
      expect(stat).to include(".gitignore")
      expect(stat).not_to include("deploy")
    end

    it "pre-commit: refuses another case and a file named deploy" do
      force_add(make_repo("cased"), "Deploy/x")
      force_add(make_repo("named"), "deploy")

      expect_refused(git(File.join(dir, "cased"), "commit", "-q", "-m", "m"), "Deploy/x")
      expect_refused(git(File.join(dir, "named"), "commit", "-q", "-m", "m"), "deploy-guard: deploy: under deploy/")
    end

    it "pre-commit: refuses a gitlink anywhere" do
      sha = "1" * 40
      { "gl" => "gl", "app/vendor/x" => "app/vendor/x" }.each_value do |gitlink|
        path = make_repo(gitlink.tr("/", "_"))
        git!(path, "update-index", "--add", "--cacheinfo", "160000,#{sha},#{gitlink}")

        expect_refused(git(path, "commit", "-q", "-m", "m"), "deploy-guard: #{gitlink}: a gitlink (mode 160000)")
      end

      nested = make_repo("nested")
      git!(File.join(nested, "deploy").tap { FileUtils.mkdir_p(it) }, "init", "-q", "-b", "main")
      write(File.join(nested, "deploy"), "secret.txt")
      git!(File.join(nested, "deploy"), "add", ".")
      git!(File.join(nested, "deploy"), "commit", "-q", "-m", "inner")
      git!(nested, "add", "-f", "deploy")
      expect_refused(git(nested, "commit", "-q", "-m", "m"), "deploy-guard: deploy:")
    end

    it "pre-commit: refuses .gitmodules, also after the gitlink is removed" do
      write(repo, ".gitmodules", "[submodule \"s\"]\n")
      git!(repo, "add", ".gitmodules")
      expect_refused(git(repo, "commit", "-q", "-m", "m"), "deploy-guard: .gitmodules: a .gitmodules")

      nested = make_repo("nested_case")
      write(nested, "sub/.GitModules")
      git!(nested, "add", "sub/.GitModules")
      expect_refused(git(nested, "commit", "-q", "-m", "m"), "deploy-guard: sub/.GitModules: a .gitmodules")

      removed = make_repo("removed")
      git!(removed, "update-index", "--add", "--cacheinfo", "160000,#{'1' * 40},gl")
      write(removed, ".gitmodules", "[submodule \"gl\"]\n")
      git!(removed, "add", ".gitmodules")
      git!(removed, "rm", "-q", "--cached", "gl")
      expect_refused(git(removed, "commit", "-q", "-m", "m"), "deploy-guard: .gitmodules: a .gitmodules")
    end

    it "pre-commit: lets an offender be removed and odd names through" do
      force_add(repo, "deploy/x")
      git!(repo, "commit", "-q", "-m", "ops", "--no-verify")
      git!(repo, "rm", "-q", "--cached", "deploy/x")
      removal = git(repo, "commit", "-q", "-m", "drop it")

      newline_path = "foo\ndeploy/x"
      write(repo, "deploy.txt")
      write(repo, "app/config/deploy.yml")
      write(repo, newline_path)
      git!(repo, "add", "--", "deploy.txt", "app/config/deploy.yml", newline_path)
      odd = git(repo, "commit", "-q", "-m", "odd names")

      expect_clean(removal)
      expect_clean(odd)
    end

    it "no hooks path: the commit goes through and the range check catches it" do
      git!(repo, "config", "--unset", "core.hooksPath")
      git!(repo, "switch", "-q", "-c", "feature")
      force_add(repo, "deploy/x")
      committed = git(repo, "commit", "-q", "-m", "ops")
      sha = head(repo)

      expect(committed.last).to be_success
      expect_refused(guard(repo, "--range", "main..HEAD"), sha, "deploy/x")
      expect(guard(repo, "--range", "main..HEAD").last.exitstatus).to eq(1)
    end
  end

  describe "the guard script" do
    it "guard: runs from a subfolder and with GIT_LITERAL_PATHSPECS=1" do
      force_add(plain, "deploy/x")
      FileUtils.mkdir_p(File.join(plain, "sub"))
      from_sub = guard(plain, chdir: File.join(plain, "sub"))
      literal = guard(plain, env: { "GIT_LITERAL_PATHSPECS" => "1" })

      expect([ from_sub.last.exitstatus, literal.last.exitstatus ]).to eq([ 1, 1 ])
      expect([ from_sub[1], literal[1] ]).to all(include("deploy-guard: deploy/x: under deploy/"))
      git!(plain, "rm", "-q", "--cached", "--", "deploy/x")
      expect_clean(guard(plain, chdir: File.join(plain, "sub")))
      expect_clean(guard(plain, env: { "GIT_LITERAL_PATHSPECS" => "1" }))
    end

    it "guard: reports every offender kind in the index, and only those" do
      git!(plain, "update-index", "--add", "--cacheinfo", "160000,#{'1' * 40},vendor/gl")
      %w[Deploy/x Deploy/y.txt sub/.gitmodules a/.GitModules].each { |file| force_add(plain, file) }
      [ "deploy.txt", "app/config/deploy.yml", "mydeploy/x", "foo\ndeploy/x" ].each { |file| force_add(plain, file) }
      out, err, status = guard(plain)

      expect(status.exitstatus).to eq(1)
      expect(out).to be_empty
      expect(err).to include(
        "deploy-guard: Deploy/x: under deploy/", "deploy-guard: Deploy/y.txt: under deploy/",
        "deploy-guard: sub/.gitmodules: a .gitmodules", "deploy-guard: a/.GitModules: a .gitmodules",
        "deploy-guard: vendor/gl: a gitlink (mode 160000)"
      )
      expect(err.lines.grep(/^deploy-guard: .*(deploy\.txt|deploy\.yml|mydeploy)/)).to be_empty
    end

    it "guard: exit 2 outside a work tree and on a bad revision" do
      clean = guard(plain)
      Dir.mkdir(File.join(dir, "not_a_repo"))
      outside = guard(File.join(dir, "not_a_repo"))
      bad_range = guard(plain, "--range", "nosuchrev..HEAD")
      bad_tree = guard(plain, "--tree", "nosuchrev")

      expect_clean(clean)
      expect(outside.last.exitstatus).to eq(2)
      expect(bad_range.last.exitstatus).to eq(2)
      expect(bad_tree.last.exitstatus).to eq(2)
      expect([ outside[1], bad_range[1] ]).to all(include("deploy-guard:"))
    end
  end

  describe "the tree check and the usage errors" do
    it "guard: --tree checks one commit's tree, and a wrong call exits 2 with a usage line" do # rubocop:disable RSpec/ExampleLength -- one scenario: a clean and an offending commit, then four wrong calls
      bad = commit_on_branch(pushed, "bad", "deploy/x", force: true)

      expect_clean(guard(pushed, "--tree", "main"))
      expect_refused(guard(pushed, "--tree", bad), bad, "deploy/x")
      wrong = [ [ "--tree" ], [ "--range" ], [ "--bogus" ], [ "--tree", "-x" ] ].map { |args| guard(pushed, *args) }
      expect(wrong.map { |result| result.last.exitstatus }).to all(eq(2))
      expect(wrong.map { |result| result[1] }).to all(include("deploy-guard:"))
    end
  end

  describe "the range check" do
    it "range: added in one commit, removed in the next" do # rubocop:disable RSpec/ExampleLength -- one scenario: two commits, the range check, then a clean branch
      git!(plain, "switch", "-q", "-c", "feature")
      force_add(plain, "deploy/x")
      git!(plain, "commit", "-q", "-m", "add ops")
      added = head(plain)
      git!(plain, "rm", "-q", "--cached", "--", "deploy/x")
      git!(plain, "commit", "-q", "-m", "remove ops")
      _out, err, status = guard(plain, "--range", "main..HEAD")

      expect(status.exitstatus).to eq(1)
      expect(err).to include("deploy-guard: #{added}: deploy/x: under deploy/")
      expect(err.lines.last).to include("not enough")
      expect(err.lines.grep(/#{head(plain)}/)).to be_empty

      git!(plain, "switch", "-q", "-c", "clean", "main")
      write(plain, "notes.txt")
      git!(plain, "add", "notes.txt")
      git!(plain, "commit", "-q", "-m", "clean")
      expect_clean(guard(plain, "--range", "main..HEAD"))
    end

    it "range: a second root commit and a subtree merge" do # rubocop:disable RSpec/ExampleLength -- one scenario per kind of unrelated history
      git!(plain, "switch", "-q", "--orphan", "unrelated")
      write(plain, "other.txt")
      git!(plain, "add", "other.txt")
      git!(plain, "commit", "-q", "-m", "unrelated root")
      root_sha = head(plain)
      unrelated = guard(plain, "--range", "main..unrelated")

      expect(unrelated.last.exitstatus).to eq(1)
      expect(unrelated[1]).to include("deploy-guard: #{root_sha}: a root commit")

      # What `git subtree add --prefix=deploy` does: merge an unrelated history, then read its tree under the prefix.
      git!(plain, "switch", "-q", "-c", "subtree", "main")
      git!(plain, "merge", "-q", "-s", "ours", "--no-commit", "--allow-unrelated-histories", "unrelated")
      git!(plain, "read-tree", "--prefix=deploy/", "-u", "unrelated")
      git!(plain, "commit", "-q", "-m", "Add deploy/ from the unrelated history")
      merge_sha = head(plain)
      subtree = guard(plain, "--range", "main..subtree")

      expect(subtree.last.exitstatus).to eq(1)
      expect(subtree[1]).to include("deploy-guard: #{merge_sha}: deploy/other.txt: under deploy/", root_sha)
    end
  end

  describe "the pre-push hook" do
    it "pre-push: refuses a push that adds an offender, passes clean pushes and deletions" do
      main_sha = git!(pushed, "rev-parse", "main").strip
      bad = commit_on_branch(pushed, "bad", "deploy/x", force: true)
      clean = commit_on_branch(pushed, "clean", "notes.txt")

      expect_refused(push_hook(new_branch("bad", bad)), bad, "deploy/x")
      expect_refused(push_hook(existing_branch("bad", bad, main_sha)), bad, "deploy/x")
      expect_refused(push_hook([ new_branch("clean", clean), new_branch("bad", bad) ]), bad, "deploy/x")
      expect_clean(push_hook(new_branch("clean", clean)))
      expect_clean(push_hook(existing_branch("clean", clean, main_sha)))
      expect_clean(push_hook(ref_line("(delete)", zero_sha, "refs/heads/gone", bad)))
    end

    it "pre-push: remote sha missing locally falls back to the new-branch range" do
      missing = "1" * 40
      bad = commit_on_branch(pushed, "bad", "deploy/x", force: true)
      clean = commit_on_branch(pushed, "clean", "notes.txt")

      expect_clean(push_hook(existing_branch("clean", clean, missing)))
      expect_refused(push_hook(existing_branch("bad", bad, missing)), bad, "deploy/x")
    end
  end

  describe "a force-push whose old tip is known here" do
    it "pre-push: checks only what the rewritten branch adds over the old tip, which isn't its ancestor" do
      old = commit_on_branch(pushed, "old", "notes.txt")
      rewritten = commit_on_branch(pushed, "rewritten", "other.txt")
      bad = commit_on_branch(pushed, "rewritten_bad", "deploy/x", force: true)

      expect_clean(push_hook(existing_branch("rewritten", rewritten, old)))
      expect_refused(push_hook(existing_branch("rewritten_bad", bad, old)), bad, "deploy/x")
    end
  end

  describe "a guard that can't run" do
    it "pre-push and pre-commit: a missing or non-executable guard fails the hook" do # rubocop:disable RSpec/ExampleLength -- one scenario: pass with the guard, then fail without it in two ways
      line = new_branch("clean", commit_on_branch(pushed, "clean", "notes.txt"))
      git!(pushed, "switch", "-q", "main")
      write(pushed, "first.txt")
      git!(pushed, "add", "first.txt")
      expect_clean(git(pushed, "commit", "-q", "-m", "with the guard"))
      expect_clean(push_hook(line))

      guard_path = File.join(pushed, ".githooks/deploy-guard")
      { "deleted" => -> { File.delete(guard_path) }, "not executable" => -> { File.chmod(0o644, guard_path) } }.each do |state, break_guard|
        File.write(guard_path, guard_files.fetch(".githooks/deploy-guard"))
        File.chmod(0o755, guard_path)
        break_guard.call
        write(pushed, "#{state}.txt".tr(" ", "_"))
        git!(pushed, "add", ".")
        commit = git(pushed, "commit", "-q", "-m", "without the guard (#{state})")

        expect([ state, commit.last.success? ]).to eq([ state, false ])
        expect([ state, push_hook(line).last.success? ]).to eq([ state, false ])
      end
    end
  end

  describe "the root's own files" do
    it "root.yml: no path filter, least privilege, pinned and range-checking" do # rubocop:disable RSpec/ExampleLength -- one workflow read, a table of its properties
      path = RepositoryRoot.path(".github/workflows/root.yml")
      workflow = YAML.load_file(path)
      app = YAML.load_file(RepositoryRoot.path(".github/workflows/app.yml"))
      triggers = workflow[true] || workflow["on"] # Psych reads the YAML key `on` as true
      jobs = workflow.fetch("jobs").values
      steps = jobs.flat_map { |job| job.fetch("steps") }
      checkouts = steps.select { |step| step["uses"].to_s.start_with?("actions/checkout@") }
      app_checkout = app["jobs"].values.flat_map { |job| job["steps"] }.find { |step| step["uses"].to_s.start_with?("actions/checkout@") }
      runs = steps.filter_map { |step| step["run"] }
      range_step = steps.find { |step| step["run"].to_s.include?("deploy-guard --range") }

      expect(triggers.keys).to contain_exactly("pull_request", "push")
      expect(triggers.values.compact.flat_map(&:keys)).to eq([ "branches" ])
      expect(triggers.dig("push", "branches")).to eq([ "main" ])
      expect([ workflow["permissions"], *jobs.map { |job| job["permissions"] } ].compact).to all(eq({ "contents" => "read" }))
      expect(workflow["permissions"] || jobs.map { |job| job["permissions"] }).to be_present
      expect(jobs).to all(include("timeout-minutes"))
      expect(checkouts).not_to be_empty
      expect(checkouts).to all(include("uses" => app_checkout["uses"], "with" => include("fetch-depth" => 0, "persist-credentials" => false)))
      expect(path.read.scan(/uses: (\S+@\h{40}) # v\d/).size).to eq(path.read.scan(/\buses:/).size)
      expect(runs.grep(/\.githooks\/deploy-guard/).size).to be >= 2
      expect(range_step["env"]).to be_present
      expect(range_step["run"]).not_to include("${{")
      expect(path.read).not_to include("bin/ci fast")
    end

    # Runs the workflow's own range step in a sandbox that holds the real scripts, so the branches of its shell (a pull
    # request without its base commit, a push's all-zero `before`, a real range) are exercised and not only read.
    it "root.yml: a pull request without its base commit fails, and a push with no `before` checks the tip only" do # rubocop:disable RSpec/ExampleLength -- one step run four ways
      step = YAML.load_file(RepositoryRoot.path(".github/workflows/root.yml")).fetch("jobs").values.flat_map { |job| job["steps"] }
                 .find { |candidate| candidate["run"].to_s.include?("deploy-guard --range") }
      base = head(repo)
      bad = commit_on_branch(repo, "bad", "deploy/x", force: true)
      run_step = ->(env) { Open3.capture3(GitSandbox::ENV_OVERRIDES.merge(env), "sh", "-c", step["run"], chdir: repo) }

      expect_refused(run_step.call("GITHUB_EVENT_NAME" => "pull_request", "BASE_SHA" => base, "HEAD_SHA" => bad), bad, "deploy/x")
      expect_clean(run_step.call("GITHUB_EVENT_NAME" => "pull_request", "BASE_SHA" => base, "HEAD_SHA" => base))
      missing = run_step.call("GITHUB_EVENT_NAME" => "pull_request", "BASE_SHA" => "1" * 40, "HEAD_SHA" => bad)
      expect([ missing.last.exitstatus, missing[1] ]).to match([ 2, a_string_including("base commit") ])
      expect(run_step.call("GITHUB_EVENT_NAME" => "push", "BASE_SHA" => zero_sha, "HEAD_SHA" => bad).last.exitstatus).to eq(0)
    end

    it "modes: the three scripts are executable in the index" do
      listing = git!(RepositoryRoot.dir.to_s, "ls-files", "-s", "--", ".githooks/deploy-guard", ".githooks/pre-commit", ".githooks/pre-push")
      modes = listing.lines.to_h { |line| line.chomp.split("\t").reverse.then { |file, info| [ file, info.split.first ] } }

      expect(modes).to eq(%w[deploy-guard pre-commit pre-push].to_h { |name| [ ".githooks/#{name}", "100755" ] })
    end
  end
end
