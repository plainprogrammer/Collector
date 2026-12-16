require "rails_helper"
require "json"
require "open3"
require "tmpdir"

# The script bin/ci's RSpec step runs, in a copy of its tooling with a stand-in for bin/rspec: its arguments and exit
# status. What the runner does with the workers is in spec/lib/wyrms_hoard/ci_worker_run_spec.rb (spec 093 decision 5).
RSpec.describe "script/ci/parallel_rspec", type: :lib do # rubocop:disable RSpec/DescribeClass -- a script, not a class
  let(:dir) { Dir.mktmpdir("parallel_rspec") }

  before do
    FileUtils.mkdir_p(%w[script/ci lib/wyrms_hoard bin].map { File.join(dir, it) })
    FileUtils.cp(Rails.root.join("script/ci/parallel_rspec"), File.join(dir, "script/ci"))
    FileUtils.cp(Rails.root.join("lib/wyrms_hoard/ci_worker_run.rb"), File.join(dir, "lib/wyrms_hoard"))
    File.write(File.join(dir, "bin/rspec"), <<~SH, perm: 0o755)
      #!/bin/sh
      echo "worker [$TEST_ENV_NUMBER] $*"
      case "$*" in *bad_spec.rb*) exit 1;; esac
    SH
  end

  after { FileUtils.remove_entry(dir) }

  # Run from another directory, as the script finds its own root.
  def run_script(*args) = Open3.capture3(RbConfig.ruby, File.join(dir, "script/ci/parallel_rspec"), *args, chdir: Dir.tmpdir)

  it "exits 0 when every worker passes, given the groups as JSON or as a file's path", :aggregate_failures do
    groups = JSON.generate([ %w[a_spec.rb], %w[b_spec.rb c_spec.rb] ])
    path = File.join(dir, "groups.json")
    File.write(path, groups)

    [ groups, path ].each do |argument|
      out, err, status = run_script("7", argument)
      expect(status.exitstatus).to eq(0), err
      expect(out).to include("worker [] --seed 7 --profile 10 a_spec.rb", "worker [2] --seed 7 --profile 10 b_spec.rb c_spec.rb")
    end
  end

  it "exits 1 when a worker fails", :aggregate_failures do
    out, _err, status = run_script("7", JSON.generate([ %w[a_spec.rb], %w[bad_spec.rb] ]))

    expect(status.exitstatus).to eq(1)
    expect(out).to include("Worker 2: CI=true bin/rspec --seed 7 --profile 10 bad_spec.rb")
  end

  it "prints its usage and runs nothing without a whole-number seed and the groups", :aggregate_failures do
    [ [], %w[7], [ "x", "[]" ] ].each do |args|
      out, err, status = run_script(*args)
      expect(status.exitstatus).to eq(1)
      expect(err).to include("usage: script/ci/parallel_rspec SEED GROUPS_JSON")
      expect(out).to eq("")
    end
  end
end
