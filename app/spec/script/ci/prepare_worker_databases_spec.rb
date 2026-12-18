require "rails_helper"
require "open3"
require "tmpdir"

# The script bin/ci's database step runs, in a copy of its tooling with a stand-in for bin/rails: its argument, its
# order and its exit status (spec 093 decision 4). The real databases are evidence in the spec's verification.md.
RSpec.describe "script/ci/prepare_worker_databases", type: :lib do # rubocop:disable RSpec/DescribeClass -- a script, not a class
  let(:dir) { Dir.mktmpdir("prepare_worker_databases") }
  let(:storage) { File.join(dir, "storage") }

  before do
    FileUtils.mkdir_p(%w[script/ci lib/wyrms_hoard bin storage].map { File.join(dir, it) })
    FileUtils.cp(Rails.root.join("script/ci/prepare_worker_databases"), File.join(dir, "script/ci"))
    FileUtils.cp(Rails.root.join("lib/wyrms_hoard/ci_worker_databases.rb"), File.join(dir, "lib/wyrms_hoard"))
  end

  after { FileUtils.remove_entry(dir) }

  # Writes bin/rails as a shell script with this body.
  def rails(body) = File.write(File.join(dir, "bin/rails"), "#!/bin/sh\n#{body}\n", perm: 0o755)

  def run_script(*args, env: {})
    Open3.capture3(env, "bash", File.join(dir, "script/ci/prepare_worker_databases"), *args, chdir: Dir.tmpdir)
  end

  it "prepares worker 1's databases, whatever TEST_ENV_NUMBER it inherits, then copies them to workers 2 to W (AC-1.11)", :aggregate_failures do
    rails 'echo "$* [$TEST_ENV_NUMBER] $RAILS_ENV"; echo primary > storage/test.sqlite3; echo prices > storage/test_prices.sqlite3'

    out, err, status = run_script("3", env: { "TEST_ENV_NUMBER" => "2" })

    expect(status.exitstatus).to eq(0), err
    expect(out).to eq("db:test:prepare [] test\n")
    expect(Dir.children(storage)).to match_array(%w[test test2 test3].flat_map { [ "#{it}.sqlite3", "#{it}_prices.sqlite3" ] })
    expect(File.read(File.join(storage, "test3_prices.sqlite3"))).to eq("prices\n")
  end

  it "fails and copies nothing when the databases can't be prepared", :aggregate_failures do
    File.write(File.join(storage, "test.sqlite3"), "stale")
    rails "exit 3"

    expect(run_script("2").last.exitstatus).to eq(3)
    expect(Dir.children(storage)).to eq(%w[test.sqlite3])
  end

  it "fails when a copy fails" do
    rails "true" # prepares no file, so there is nothing to copy

    expect(run_script("2").last.exitstatus).not_to eq(0)
  end

  it "prints its usage and prepares nothing without a whole number of workers", :aggregate_failures do
    rails "touch storage/prepared"

    [ [], %w[0], %w[two], %w[-1] ].each do |args|
      _out, err, status = run_script(*args)
      expect(status.exitstatus).to eq(64)
      expect(err).to include("a whole number, 1 or more")
    end
    expect(Dir.children(storage)).to be_empty
  end
end
