require "rails_helper"
require "json"
require "tmpdir"

# File-shape checks for bin/ci's definition (spec 035). The runs themselves are evidenced in
# docs/specs/035-ci-shards/verification.md (AC-1.1–AC-1.4, AC-1.7, AC-1.9).
RSpec.describe "The CI definition", type: :config do # rubocop:disable RSpec/DescribeClass -- verifies config files
  it "prints the 10 slowest examples on every RSpec run (AC-1.9, decision 8)", :aggregate_failures do
    rspec_commands = Rails.root.join("config/ci.rb").readlines(chomp: true).grep(/"bin\/rspec\b/)

    expect(rspec_commands).not_to be_empty
    expect(rspec_commands).to all(include("--profile 10"))
  end

  it "runs YARD in bin/ci checks, after the style step and not with the RSpec group, and never reads its cache (spec 054 AC-2.3, AC-2.8)", :aggregate_failures do
    lines = Rails.root.join("config/ci.rb").readlines(chomp: true).map(&:strip)
    yard = lines.index('step "Docs: YARD builds without warnings", "bin/yard doc --no-cache"')

    expect(yard).not_to be_nil
    expect(yard).to be > lines.index('step "Style: Ruby", "bin/rubocop"')
    expect(yard).to be < lines.index { it.start_with?('step "Security: Brakeman') }
    expect(yard).to be > lines.index("if run_checks")
    expect(yard).to be < lines.each_index.find { |i| i > lines.index("if run_checks") && lines[i] == "end" }
  end

  it "runs the comment ratchet in bin/ci checks, directly after the YARD step and not with the RSpec group (spec 056 AC-4.1)", :aggregate_failures do
    lines = Rails.root.join("config/ci.rb").readlines(chomp: true).map(&:strip)
    yard = lines.index('step "Docs: YARD builds without warnings", "bin/yard doc --no-cache"')
    ratchet = lines.index('step "Docs: new and changed public code has a comment", "ruby script/yard/comment_ratchet.rb"')
    guarded = lines.index("if run_checks")

    expect(ratchet).not_to be_nil
    expect(ratchet).to eq(yard + 1)
    expect(ratchet).to be > guarded
    expect(ratchet).to be < lines.each_index.find { |i| i > guarded && lines[i] == "end" }
  end

  it "runs the licence check in bin/ci checks, directly after the importmap audit and not with the RSpec group (spec 091 AC-4.1)", :aggregate_failures do
    lines = Rails.root.join("config/ci.rb").readlines(chomp: true).map(&:strip)
    audit = lines.index('step "Security: Importmap vulnerability audit", "bin/importmap audit"')
    licences = lines.index('step "Licences: dependencies are under allowed licences", "bin/rails licences:check"')
    guarded = lines.index("if run_checks")

    expect(licences).not_to be_nil
    expect(licences).to eq(audit + 1)
    expect(licences).to be < lines.each_index.find { |i| i > guarded && lines[i] == "end" }
  end

  it "runs setup with --ci (spec 093 AC-5.1)" do
    lines = Rails.root.join("config/ci.rb").readlines(chomp: true).map(&:strip)

    expect(lines).to include('step "Setup", "bin/setup --skip-server --ci"')
  end

  it "prepares the worker databases right before the RSpec step, and neither runs in bin/ci checks (spec 093 AC-1.1)", :aggregate_failures do
    lines = Rails.root.join("config/ci.rb").readlines(chomp: true).map(&:strip)
    database = lines.index { it.start_with?('step "Tests: prepare worker databases"') }
    rspec = lines.index { it.start_with?('step "Tests: RSpec"') }

    expect(database).not_to be_nil
    expect(rspec).to be > database
    expect(lines[(database - 3)..(database - 1)]).to match([ "if run_rspec", /\A#/, "CI_LOCK.share_with_children" ])
    expect(lines).to include("run_rspec = group != :checks")
    expect(lines.index("if run_checks")).to be < database
  end

  # Runs the real config/ci.rb in a copy of its tooling, with CI.run stubbed to print its steps (spec 093 AC-1.5, AC-1.12).
  describe "the group's refusals before any step", :aggregate_failures do
    let(:dir) { Dir.mktmpdir("ci_definition") }
    let(:runner) { "CI = Class.new { def self.run(&b) = new.instance_eval(&b); def step(name, *command) = puts(\"STEP \#{name}: \#{command.join(\" \")} [\#{ENV[\"TEST_ENV_NUMBER\"].inspect}]\") }; load \"config/ci.rb\"" }

    before do
      FileUtils.mkdir_p([ File.join(dir, "config"), File.join(dir, "lib/wyrms_hoard"), File.join(dir, "tmp") ])
      FileUtils.cp(Rails.root.join("config/ci.rb"), File.join(dir, "config"))
      %w[ci_groups ci_lock ci_shard ci_workers].each { FileUtils.cp(Rails.root.join("lib/wyrms_hoard/#{it}.rb"), File.join(dir, "lib/wyrms_hoard")) }
    end

    after { FileUtils.remove_entry(dir) }

    def run_ci(*args, env: {})
      Open3.capture3({ "PARALLEL_TEST_PROCESSORS" => nil, "SEED" => nil }.merge(env), RbConfig.ruby, "-e", runner, "--", *args, chdir: dir)
    end

    it "stops worker groups on an invalid PARALLEL_TEST_PROCESSORS, naming the range, and ignores it for checks and serial" do
      out, err, status = run_ci("fast", env: { "PARALLEL_TEST_PROCESSORS" => "0" })
      expect(status.exitstatus).not_to eq(0)
      expect(err).to include("1 to 16")
      expect(out).not_to include("STEP")

      %w[checks].each do |group|
        out, _err, status = run_ci(group, env: { "PARALLEL_TEST_PROCESSORS" => "0" })
        expect(status.exitstatus).to eq(0)
        expect(out).to include("STEP Setup")
      end
      out, _err, status = run_ci("rspec", "serial", env: { "PARALLEL_TEST_PROCESSORS" => "0" })
      expect(status.exitstatus).to eq(0)
      expect(out).to include("STEP Tests: RSpec", "Seed: ")
    end

    it "stops an RSpec group on a SEED that isn't a whole number, with one line, and ignores it for checks (the implementation review's M5)" do
      %w[abc -1 1.5].each do |seed|
        out, err, status = run_ci("rspec", "serial", env: { "SEED" => seed })
        expect(status.exitstatus).not_to eq(0)
        expect(err).to eq("SEED must be a whole number, got #{seed.inspect}\n")
        expect(out).not_to include("STEP")
      end
      expect(run_ci("checks", env: { "SEED" => "abc" }).last.exitstatus).to eq(0)
    end

    it "uses the SEED it is given, and draws one when it is empty (the implementation review's M5)" do
      expect(run_ci("rspec", "serial", env: { "SEED" => "4242" }).first).to include("Seed: 4242\n", "bin/rspec --seed 4242 --profile 10")
      expect(run_ci("rspec", "serial", env: { "SEED" => "" }).first).to match(/^Seed: [1-9]\d*$/)
    end

    it "runs the serial suite as worker 1 whatever TEST_ENV_NUMBER it inherits (AC-3.1, the implementation review's M4)" do
      out, _err, _status = run_ci("rspec", "serial", env: { "TEST_ENV_NUMBER" => "2" })

      expect(out[/^STEP Tests: RSpec.*$/]).to end_with('[""]')
    end

    it "stops on a group it doesn't know, before any step" do
      out, err, status = run_ci("rspec", "5/4")
      expect(status.exitstatus).not_to eq(0)
      expect(err).not_to be_empty
      expect(out).not_to include("STEP")
    end

    it "stops a run whose checkout's lock is held, naming the holder" do
      require_relative "../../lib/wyrms_hoard/ci_lock"
      lock = WyrmsHoard::CiLock.acquire!(path: File.join(dir, "tmp/ci.lock"), group: :rspec)

      out, err, status = run_ci("fast")
      expect(status.exitstatus).not_to eq(0)
      expect(err).to include("process #{Process.pid}", "group rspec")
      expect(out).not_to include("STEP")
    ensure
      lock&.release
    end
  end

  # The wiring of the groups that run workers, read from a sandbox's steps and groups file (the implementation review's M10).
  describe "the groups that run workers", :aggregate_failures do
    let(:dir) { Dir.mktmpdir("ci_definition") }
    let(:runner) { "CI = Class.new { def self.run(&b) = new.instance_eval(&b); def step(name, *command) = puts(\"STEP \#{name}: \#{command.join(\" \")}\") }; load \"config/ci.rb\"" }
    let(:quick) { %w[spec/a_spec.rb spec/models/b_spec.rb spec/models/c_spec.rb spec/requests/d_spec.rb] }
    let(:system_specs) { %w[spec/system/e_spec.rb spec/system/f_spec.rb] }

    before do
      FileUtils.mkdir_p(%w[config lib/wyrms_hoard tmp spec/models spec/requests spec/system].map { File.join(dir, it) })
      FileUtils.cp(Rails.root.join("config/ci.rb"), File.join(dir, "config"))
      %w[ci_groups ci_lock ci_shard ci_workers].each { FileUtils.cp(Rails.root.join("lib/wyrms_hoard/#{it}.rb"), File.join(dir, "lib/wyrms_hoard")) }
      (quick + system_specs).each { File.write(File.join(dir, it), "# #{it}\n") }
    end

    after { FileUtils.remove_entry(dir) }

    # Runs bin/ci's definition with two workers and seed 7; returns its output and the groups it wrote.
    def run_groups(*args)
      env = { "PARALLEL_TEST_PROCESSORS" => "2", "SEED" => "7" }
      out, err, status = Open3.capture3(env, RbConfig.ruby, "-e", runner, "--", *args, chdir: dir)
      expect(status.exitstatus).to eq(0), err
      [ out, JSON.parse(File.read(File.join(dir, "tmp/ci_groups.json"))) ]
    end

    it "gives plain bin/ci and bin/ci rspec every file, over W workers, and passes on W, the seed and the groups (AC-1.1, AC-1.2)" do
      [ [], %w[rspec] ].each do |args|
        out, groups = run_groups(*args)

        expect(groups.size).to eq(2)
        expect(groups.flatten).to match_array(quick + system_specs)
        expect(out).to include("Workers: 2 (PARALLEL_TEST_PROCESSORS)", "Seed: 7", "Worker 1: 3 files", "Worker 2: 3 files")
        expect(out).to include("STEP Tests: prepare worker databases: script/ci/prepare_worker_databases 2\n" \
                               "STEP Tests: RSpec: script/ci/parallel_rspec 7 tmp/ci_groups.json\n")
        expect(out.include?("STEP Style: Ruby")).to be(args.empty?)
      end
    end

    it "gives bin/ci fast every file but the system specs, and no checks (AC-2.1)" do
      out, groups = run_groups("fast")

      expect(groups.flatten).to match_array(quick)
      expect(out).to include("STEP Tests: RSpec: script/ci/parallel_rspec 7 tmp/ci_groups.json")
      expect(out).not_to include("STEP Style: Ruby")
    end

    it "gives the shards every file once between them, names the shard in the lock and prints its replay (AC-4.1)" do
      shards = [ 1, 2 ].map do |n|
        out, groups = run_groups("rspec", "#{n}/2")
        expect(File.read(File.join(dir, "tmp/ci.lock"))).to end_with(" rspec #{n}/2\n")
        expect(out).to include("Shard #{n}/2: 3 files, grouped by filesize, seed 7", "Balance may be worse: no run-time log",
          "Replay: CI=true bin/rspec --seed 7")
        groups.flatten
      end

      expect(shards.flatten).to match_array(quick + system_specs)
    end
  end

  # The lock is shared from the database step on and not before: setup may start a daemon that would hold it for good.
  it "shares the lock with the database and RSpec steps, not with setup (spec 093, the implementation review's I1)" do
    lines = Rails.root.join("config/ci.rb").readlines(chomp: true).map(&:strip)
    share = lines.index("CI_LOCK.share_with_children")

    expect(share).to be_between(lines.rindex("if run_rspec"), lines.index { it.start_with?('step "Tests: prepare worker databases"') })
  end

  it "runs the old-name check in bin/ci checks, directly after the licence check and not with the RSpec group (spec 092 AC-7.8)", :aggregate_failures do
    lines = Rails.root.join("config/ci.rb").readlines(chomp: true).map(&:strip)
    licences = lines.index('step "Licences: dependencies are under allowed licences", "bin/rails licences:check"')
    check = lines.index('step "Names: the old name stays out", "ruby script/old_name/check.rb"')
    guarded = lines.index("if run_checks")

    expect(check).to eq(licences + 1)
    expect(check).to be < lines.each_index.find { |i| i > guarded && lines[i] == "end" }
  end

  it "lets a session run bin/ci and its groups without a permission prompt (AC-1.8)" do
    allowed = JSON.parse(Rails.root.join(".claude/settings.json").read).dig("permissions", "allow")

    expect(allowed).to include("Bash(bin/ci)", "Bash(bin/ci *)")
  end

  # The rules are relative to the session's folder, which is app/ (spec 095 decision 5): `./Dockerfile` is the app's, and
  # the workflows, which are at the repository root, are reached with `..`. Lifted for the move by #495, put back here.
  describe "the permission rules in .claude/settings.json (spec 095 AC-3.7)" do
    let(:permissions) { JSON.parse(Rails.root.join(".claude/settings.json").read).fetch("permissions") }

    it "asks before an edit of the Dockerfile, the workflows and the deploy configuration", :aggregate_failures do
      expect(permissions["ask"]).to include("Edit(./config/deploy*.yml)", "Edit(./Dockerfile)", "Edit(//**/.github/workflows/**)")
    end

    it "still denies reading and editing the secrets", :aggregate_failures do
      expect(permissions["deny"]).to include("Read(./config/master.key)", "Edit(./config/master.key)", "Read(./.kamal/secrets*)",
        "Edit(./.kamal/secrets*)", "Read(./storage/**)", "Edit(./storage/**)", "Read(.env)", "Read(.env.*)", "Read(*.key)", "Read(*.sqlite3)")
    end
  end

  describe "the git hooks in .claude/settings.json" do
    let(:hooks) do
      JSON.parse(Rails.root.join(".claude/settings.json").read).dig("hooks", "PreToolUse")
        .select { it["matcher"] == "Bash" }.flat_map { it["hooks"] }
    end
    let(:commit_hook) { hooks.find { it["command"].include?("commit") } }
    let(:push_hook) { hooks.find { it["command"].include?("push") } }

    it "keep blocking when they fail or time out (AC-3.6, decision 1)", :aggregate_failures do
      expect(commit_hook).to include("onFailure" => "block")
      expect(push_hook).to include("onFailure" => "block")
    end

    it "run the pre-push hook script in Ruby, with no jq (AC-3.6)", :aggregate_failures do
      expect(push_hook["command"]).to include(".claude/hooks/pre_push_ci.rb")
      expect(push_hook["command"]).not_to include("jq")
      expect(Rails.root.join(".claude/hooks/pre_push_ci.rb")).to exist
    end
  end

  # A session Orca starts has macOS's Ruby 2.6 first on its PATH, so a hook that runs Ruby bare fails and
  # blocks every commit (#270). Each Ruby the hooks run goes through script/worktree/with_mise --optional,
  # which picks .ruby-version's Ruby where mise exists and changes nothing where it doesn't (CI, cloud).
  describe "the Ruby the hooks in .claude/settings.json run (#270)" do
    let(:commands) do
      JSON.parse(Rails.root.join(".claude/settings.json").read).fetch("hooks").values.flatten
        .flat_map { it["hooks"] }.map { it["command"] }
    end
    let(:ruby_commands) { commands.select { it.match?(%r{bin/rubocop|bin/brakeman|pre_push_ci\.rb}) } }

    it "picks the runner from script/worktree/with_mise --optional", :aggregate_failures do
      expect(ruby_commands.size).to eq(3)
      expect(ruby_commands).to all(include("[ -x script/worktree/with_mise ] && w='script/worktree/with_mise --optional'"))
    end

    it "runs RuboCop, Brakeman and the pre-push script through that runner", :aggregate_failures do
      all = ruby_commands.join("\n")

      expect(all).to include("$($w bin/rubocop", "-r $w bin/rubocop", "then $w bin/brakeman", 'exec $w ruby "$h"')
      expect(all).not_to match(%r{(\$\(|-r|then|exec) (bin/rubocop|bin/brakeman|ruby )})
    end
  end

  describe ".claude/hooks/pre_push_ci.rb" do
    # The hook runs with the session's locale, which may be C (US-ASCII), while the tool call's JSON is UTF-8.
    it "lets a command that only mentions push through, whatever its characters and the locale (FR-4)",
       :aggregate_failures do
      input = JSON.generate("tool_input" => { "command" => "grep Pre-push log # ✅ ❌" },
                            "cwd" => Rails.root.to_s)
      env = { "LANG" => "C", "LC_ALL" => "C", "CLAUDE_PROJECT_DIR" => Rails.root.to_s }

      _out, err, status = Bundler.with_unbundled_env do
        Open3.capture3(env, "ruby", Rails.root.join(".claude/hooks/pre_push_ci.rb").to_s, stdin_data: input)
      end

      expect(err).to eq("")
      expect(status.exitstatus).to eq(0)
    end

    # The real hook script against a sandbox project whose bin/ci is a stub (spec 035 decision 3, FR-4).
    context "with a sandbox project", :git_sandbox do
      let(:dir) { File.realpath(Dir.mktmpdir("pre_push_ci")) }
      let(:repo) do
        new_repo(File.join(dir, "repo"), extra_files: { ".gitignore" => "/bin/\n" }).tap do |path|
          stub = File.join(path, "bin/ci")
          FileUtils.mkdir_p(File.dirname(stub))
          File.write(stub, "#!/bin/sh\necho \"STUB bin/ci $*\"\necho \"STUB pwd $(pwd -P)\"\nexit \"${STUB_EXIT:-0}\"\n")
          File.chmod(0o755, stub)
          git!(path, "switch", "-q", "-c", "feature")
        end
      end

      after { FileUtils.remove_entry(dir) }

      def run_hook(command, cwd: repo, stub_exit: "0")
        input = JSON.generate("tool_input" => { "command" => command }, "cwd" => cwd)
        env = GitSandbox::ENV_OVERRIDES.merge("LANG" => "C", "LC_ALL" => "C", "CLAUDE_PROJECT_DIR" => repo,
                                              "STUB_EXIT" => stub_exit)
        _out, err, status = Bundler.with_unbundled_env do
          Open3.capture3(env, "ruby", Rails.root.join(".claude/hooks/pre_push_ci.rb").to_s, stdin_data: input)
        end
        [ err, status.exitstatus ]
      end

      def documentation_only_branch
        git!(repo, "update-ref", "refs/remotes/origin/main", "main")
        FileUtils.mkdir_p(File.join(repo, "docs"))
        File.write(File.join(repo, "docs/a.md"), "x\n")
        git!(repo, "add", "-A")
        git!(repo, "commit", "-q", "-m", "docs")
      end

      it "runs the full bin/ci in the project when a cd directory can't be resolved (FR-4)", :aggregate_failures do
        [
          [ "cd \"$X\" && git push origin main", "$X" ],
          [ "cd /nonexistent && git push", "/nonexistent" ],
          [ "cd `pwd` && git push", "`pwd`" ],
          [ "git -C /nonexistent push", "/nonexistent" ]
        ].each do |command, named|
          err, status = run_hook(command)
          expect(err).to include("running bin/ci in #{repo} (checkout unresolved: "), "#{command}: #{err}"
          expect(err).to include(named), "#{command}: #{err}"
          expect(err).to include("STUB bin/ci \n", "STUB pwd #{repo}\n"), "#{command}: #{err}"
          expect(status).to eq(0), command
        end
      end

      it "skips bin/ci for a checkout of another repository (decision 3)", :aggregate_failures do
        other = new_repo(File.join(dir, "other"))

        err, status = run_hook("cd #{other} && git push")
        expect(err).to include("#{other} is not this project's repository; skipping bin/ci")
        expect(err).not_to include("STUB")
        expect(status).to eq(0)
      end

      it "runs bin/ci checks for a documentation-only branch and an accepted push form (AC-3.3)", :aggregate_failures do
        documentation_only_branch

        err, status = run_hook("git push origin feature")
        expect(err).to include("running bin/ci checks in #{repo} (documentation-only branch (1 file): skipping RSpec)")
        expect(err).to include("STUB bin/ci checks\n")
        expect(status).to eq(0)
      end

      it "blocks the push when bin/ci checks fails (AC-3.3)", :aggregate_failures do
        documentation_only_branch

        err, status = run_hook("git push origin feature", stub_exit: "1")
        expect(err).to include("STUB bin/ci checks\n", "bin/ci failed in #{repo}")
        expect(status).to eq(2)
      end

      it "blocks the push when the full bin/ci fails (FR-4)", :aggregate_failures do
        documentation_only_branch

        err, status = run_hook("git push --tags", stub_exit: "1")
        expect(err).to include("running bin/ci in #{repo} (push form not eligible", "STUB bin/ci \n", "bin/ci failed in #{repo}")
        expect(status).to eq(2)
      end

      # Spec 095 decision 11: after the move the app (and its bin/ci) is in app/ and the hook runs it from there.
      context "when the app is in app/ (the new layout)" do # rubocop:disable RSpec/NestedGroups -- the sandbox project is its parent, the layout the variant
        let(:repo) do
          new_repo(File.join(dir, "repo"), app: true, extra_files: { "app/.gitignore" => "/bin/\n" }).tap do |path|
            stub = File.join(path, "app/bin/ci")
            FileUtils.mkdir_p(File.dirname(stub))
            File.write(stub, "#!/bin/sh\necho \"STUB bin/ci $*\"\necho \"STUB pwd $(pwd -P)\"\nexit \"${STUB_EXIT:-0}\"\n")
            File.chmod(0o755, stub)
            git!(path, "switch", "-q", "-c", "feature")
            git!(path, "update-ref", "refs/remotes/origin/main", "main")
          end
        end

        def commit_file(path)
          FileUtils.mkdir_p(File.dirname(File.join(repo, path)))
          File.write(File.join(repo, path), "x\n")
          git!(repo, "add", "-A")
          git!(repo, "commit", "-q", "-m", path)
        end

        it "runs app/bin/ci from app/ for a branch that changed the app", :aggregate_failures do
          commit_file("app/lib/x.rb")

          err, status = run_hook("git push origin feature")
          expect(err).to include("running bin/ci in #{repo}/app (", "STUB pwd #{repo}/app\n")
          expect(status).to eq(0)
        end

        it "blocks the push when app/bin/ci fails", :aggregate_failures do
          commit_file("app/lib/x.rb")

          err, status = run_hook("git push origin feature", stub_exit: "1")
          expect(err).to include("bin/ci failed in #{repo}/app")
          expect(status).to eq(2)
        end

        it "runs nothing for a branch that changed only a root document the app's CI does not read", :aggregate_failures do
          commit_file("docs/repository-layout.md")

          err, status = run_hook("git push origin feature")
          expect(err).to include("Pre-push: skipping bin/ci (no path the app's CI reads changed")
          expect(err).not_to include("STUB")
          expect(status).to eq(0)
        end

        it "runs only the checks for a documentation change under app/docs", :aggregate_failures do
          commit_file("app/docs/specs/x.md")

          err, status = run_hook("git push origin feature")
          expect(err).to include("STUB bin/ci checks\n", "STUB pwd #{repo}/app\n")
          expect(status).to eq(0)
        end
      end
    end
  end
end
