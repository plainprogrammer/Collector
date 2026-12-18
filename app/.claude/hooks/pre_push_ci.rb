#!/usr/bin/env ruby
# The pre-push hook (spec 035 Story 3, FR-4), run by .claude/settings.json with the Bash tool call's JSON on stdin.
# Before a push from this project's repository it runs bin/ci, or bin/ci checks for a documentation-only branch
# pushed with a plain push form (decision 3), or nothing for a branch that changed no path the app's CI reads (spec 095:
# in the new layout a change to the repository's other sides starts no app CI, so there is no app gate). It exits 0
# only for a command that isn't a push, a resolved checkout outside this repository, a checkout without an
# executable bin/ci, or that nothing-to-run case; every error blocks the push (exit 2).
#
# It knows both layouts (spec 095 decision 11): the app's bin/ci is app/bin/ci in the new layout, run from app/, and
# bin/ci at the repository root in the old one. A checkout with neither runs nothing (FR-4).

begin
  require "json"
  require File.expand_path("../../lib/wyrms_hoard/push_scope", __dir__)

  scope = WyrmsHoard::PushScope
  # The tool call's JSON is UTF-8 whatever the locale; under LANG=C Ruby would read it as US-ASCII.
  input = JSON.parse($stdin.read.force_encoding(Encoding::UTF_8))
  command = input.dig("tool_input", "command").to_s
  exit 0 unless scope.push?(command)

  common_dir = ->(dir) { File.realpath(File.expand_path(scope.git!(dir, "rev-parse", "--git-common-dir").strip, dir)) }
  project_dir = ENV["CLAUDE_PROJECT_DIR"].to_s.empty? ? File.expand_path("../..", __dir__) : ENV["CLAUDE_PROJECT_DIR"]
  project = common_dir.call(project_dir)

  # The checkout the push runs in: the tool call's cwd, then a leading `cd <dir>`, then `git -C <dir>`.
  parsed = scope.parse(command, current_branch: nil)
  dir = input["cwd"].to_s.empty? ? project_dir : input["cwd"]
  dir = File.expand_path(parsed.cd, dir) if parsed.cd
  dir = File.expand_path(parsed.git_c, dir) if parsed.git_c
  # Only a resolved checkout of another repository is skipped (decision 3). A directory that can't be resolved runs
  # the full bin/ci in this project's checkout (FR-4); if that can't be resolved either, the push is blocked.
  checkout, unresolved = begin
    raise scope::Unknown, "the directory holds a shell expansion" if [ parsed.cd, parsed.git_c ].compact.any? { |text| text.match?(/[$`]/) }

    root = scope.git!(dir, "rev-parse", "--show-toplevel").strip
    if common_dir.call(root) != project
      warn "Pre-push: #{root} is not this project's repository; skipping bin/ci."
      exit 0
    end
    [ root, nil ]
  rescue scope::Unknown, SystemCallError => error
    [ scope.git!(project_dir, "rev-parse", "--show-toplevel").strip, "checkout unresolved: #{dir}: #{error.message}" ]
  end
  ci_dir = [ "app", "." ].map { File.expand_path(it, checkout) }.find { File.executable?(File.join(it, "bin/ci")) }
  exit 0 unless ci_dir

  args, reason =
    if unresolved
      [ [], unresolved ]
    else
      scope.decide(command, directory: checkout, current_branch: scope.current_branch(checkout))
    end
  if args.nil?
    warn "Pre-push: skipping bin/ci (#{reason})"
    exit 0
  end
  warn "Pre-push: running #{[ "bin/ci", *args ].join(' ')} in #{ci_dir} (#{reason})"
  unless system("bin/ci", *args, chdir: ci_dir, out: :err)
    warn "Pre-push: bin/ci failed in #{ci_dir}. Fix the failing step before pushing."
    exit 2
  end
rescue SystemExit
  raise
rescue Exception => error # rubocop:disable Lint/RescueException -- an uncaught error exits 1, which doesn't block (FR-4)
  warn "Pre-push: hook error (#{error.class}: #{error.message}); blocking the push."
  exit 2
end
