# Run using bin/ci. Groups (spec 035 decision 4, spec 093 decision 2): bin/ci, bin/ci checks, bin/ci rspec,
# bin/ci rspec N/M, bin/ci rspec serial, bin/ci fast.
require "fileutils"
require "json"
require "shellwords"
require_relative "../lib/wyrms_hoard/ci_groups"
require_relative "../lib/wyrms_hoard/ci_lock"
require_relative "../lib/wyrms_hoard/ci_shard"
require_relative "../lib/wyrms_hoard/ci_workers"

begin
  selection = WyrmsHoard::CiGroups.parse(ARGV)
rescue WyrmsHoard::CiGroups::Unknown => error
  abort error.message
end

group = selection.group
run_checks = %i[all checks].include?(group)
run_rspec = group != :checks
parallel = %i[all rspec fast].include?(group)

# Everything below runs before the first step, so a refusal never leaves a half-run behind (spec 093 AC-1.5, AC-1.12).
workers = 1
if parallel
  begin
    count = WyrmsHoard::CiWorkers.count(env: ENV, processors: WyrmsHoard::CiWorkers.available_processors)
  rescue WyrmsHoard::CiWorkers::Invalid => error
    abort error.message
  end
  workers = count.workers
end

if run_rspec
  # Every RSpec run prints the 10 slowest examples (spec 035 decision 8) and fixes its seed, so a failure replays exactly.
  # An empty SEED counts as unset, as an empty PARALLEL_TEST_PROCESSORS does.
  seed = ENV["SEED"].to_s
  seed = rand(1..65_535).to_s if seed.empty?
  abort "SEED must be a whole number, got #{seed.inspect}" unless seed.match?(/\A\d+\z/)

  # This process and its steps are worker 1, whose databases the database step prepares; the runner numbers the others.
  ENV["TEST_ENV_NUMBER"] = ""

  # Held for the life of this process, which owns the lock through the open file, and shared below with the steps that
  # use the databases (spec 093 decision 4).
  CI_LOCK = begin
    WyrmsHoard::CiLock.acquire!(path: "tmp/ci.lock", group: selection.index ? "rspec #{selection.index}/#{selection.total}" : group)
  rescue WyrmsHoard::CiLock::Held => error
    abort error.message
  end
end

if parallel
  shard = WyrmsHoard::CiShard.new(index: selection.index, total: selection.total) if selection.index
  files = if shard
    shard.files
  else
    all = Dir.glob("spec/**/*_spec.rb").sort
    group == :fast ? WyrmsHoard::CiWorkers.fast_files(all) : all
  end
  worker_groups = WyrmsHoard::CiWorkers.groups(files, workers: workers)
  FileUtils.mkdir_p("tmp")
  File.write("tmp/ci_groups.json", JSON.generate(worker_groups))

  if shard
    puts "Shard #{selection.index}/#{selection.total}: #{files.size} files, grouped by #{shard.grouping}, seed #{seed}"
    puts "Balance may be worse: no run-time log at #{WyrmsHoard::CiShard::RUNTIME_LOG}" if shard.grouping == :filesize
    puts "Replay: #{WyrmsHoard::CiShard.replay_command(files:, seed:)}"
  end
  puts "Workers: #{workers} (#{count.source})"
  puts "Seed: #{seed}"
  worker_groups.each_with_index { |list, i| puts "Worker #{i + 1}: #{list.size} files" }
elsif run_rspec
  puts "Seed: #{seed}"
end

CI.run do
  step "Setup", "bin/setup --skip-server --ci"

  if run_checks
    step "Upgrade: released migrations unchanged", "ruby script/upgrade/guard.rb"
    step "Style: Ruby", "bin/rubocop"
    step "Docs: YARD builds without warnings", "bin/yard doc --no-cache"
    step "Docs: new and changed public code has a comment", "ruby script/yard/comment_ratchet.rb"
    step "Security: Brakeman code analysis", "bin/brakeman --quiet --no-pager --exit-on-warn --exit-on-error"
    step "Security: Gem audit", "bin/bundler-audit"
    step "Security: Importmap vulnerability audit", "bin/importmap audit"
    step "Licences: dependencies are under allowed licences", "bin/rails licences:check"
    step "Names: the old name stays out", "ruby script/old_name/check.rb"
  end

  if run_rspec
    # Not before setup, which may start a daemon that would hold the lock for good.
    CI_LOCK.share_with_children
    step "Tests: prepare worker databases", "script/ci/prepare_worker_databases #{workers}"
    if group == :serial
      step "Tests: RSpec", "bin/rspec --seed #{seed} --profile 10"
    else
      step "Tests: RSpec", "script/ci/parallel_rspec #{seed} tmp/ci_groups.json"
    end
  end

  # Optional: set a green GitHub commit status to unblock PR merge.
  # Requires the `gh` CLI and `gh extension install basecamp/gh-signoff`.
  # if success?
  #   step "Signoff: All systems go. Ready for merge and deploy.", "gh signoff"
  # else
  #   failure "Signoff: CI failed. Do not merge or deploy.", "Fix the issues and try again."
  # end
end
