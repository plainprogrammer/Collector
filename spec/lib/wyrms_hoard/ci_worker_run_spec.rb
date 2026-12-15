require "rails_helper"
require "stringio"
require "tmpdir"
require Rails.root.join("lib/wyrms_hoard/ci_worker_run").to_s

# Spec 093 decision 5's runner. Every example runs real RSpec processes on throwaway spec files in a temp directory,
# never the real suite.
RSpec.describe WyrmsHoard::CiWorkerRun, type: :lib do
  let(:rspec_command) { [ RbConfig.ruby, Gem.bin_path("rspec-core", "rspec") ] }
  let(:out) { StringIO.new }

  around do |example|
    Dir.mktmpdir("ci_worker_run") { |dir| Dir.chdir(dir) { example.run } }
  end

  def spec_file(name, body)
    File.write(name, "RSpec.describe #{name.inspect} do\n#{body}\nend\n")
    name
  end

  def run_workers(groups, **options)
    described_class.new(groups: groups, seed: 4242, out: out, command: rspec_command, **options)
  end

  it "refuses a worker with no files, which RSpec would run as the whole suite (controller ruling, Wave 1)" do
    expect { described_class.new(groups: [ [ "a_spec.rb" ], [] ], seed: 1, out:) }.to raise_error(ArgumentError, /worker 2 has no files/)
  end

  it "reads a worker log with non-ASCII output under a C locale (found by the bin/ci fast smoke run)", :aggregate_failures do
    spec_file("a_spec.rb", '  it("prints a check") { puts "✅ é"; expect(1).to eq(1) }')
    previous = Encoding.default_external
    Encoding.default_external = Encoding::US_ASCII
    result = run_workers([ [ "a_spec.rb" ] ]).call
    Encoding.default_external = previous

    expect(result).to be(true)
    expect(out.string).to include("Worker 1: passed", "✅")
  ensure
    Encoding.default_external = previous
  end

  it "returns true when every worker passes (AC-1.9)", :aggregate_failures do
    run = described_class.new(groups: [ [ "a_spec.rb" ], [ "b_spec.rb" ] ], seed: 1, out: StringIO.new, command: %w[true])

    expect(run.call).to be(true)
  end

  context "when two groups pass" do
    it "prints an end line and a block per worker, in order, and no replay (AC-1.9)", :aggregate_failures do
      groups = [ [ spec_file("a_spec.rb", "it('a') { expect(1).to eq(1) }") ],
                 [ spec_file("b_spec.rb", "it('b') { expect(1).to eq(1) }") ] ]

      expect(run_workers(groups).call).to be(true)
      text = out.string
      expect(text.scan(/^Worker \d: passed — 1 examples, 0 failures, [\d.]+ s$/).size).to eq(2)
      expect(text.index("--- Worker 1 (1 files) ---")).to be < text.index("--- Worker 2 (1 files) ---")
      expect(text).not_to include("Failed workers:")
      expect(text).to include("Top 1 slowest examples").twice
    end
  end

  context "when group 2 has a failing example" do
    let(:groups) do
      [ [ spec_file("a_spec.rb", "it('a') { expect(1).to eq(1) }") ],
        [ spec_file("c_spec.rb", "it('c1') { expect(1).to eq(1) }"), spec_file("b_spec.rb", "it('b') { expect(1).to eq(2) }") ] ]
    end

    it "fails and gives exactly one replay for group 2, files in order with the seed (AC-1.7)", :aggregate_failures do
      expect(run_workers(groups).call).to be(false)
      text = out.string
      expect(text).to match(/^Worker 2: failed — 2 examples, 1 failures/)
      expect(text.scan(/^Worker \d: CI=true/).size).to eq(1)
      expect(text).to include("Worker 2: CI=true bin/rspec --seed 4242 --profile 10 c_spec.rb b_spec.rb")
    end

    it "gives a replay that reproduces the failure (AC-1.7)", :aggregate_failures do
      run_workers(groups).call
      replay = out.string[/^Worker 2: (CI=true bin\/rspec .*)$/, 1]
      argv = replay.sub("CI=true bin/rspec", "").split
      output = IO.popen({ "CI" => "true" }, rspec_command + argv, err: [ :child, :out ], &:read)

      expect(output).to include("1 failure").and include("b_spec.rb:2")
      expect($?.success?).to be(false)
    end
  end

  it "reports a worker killed by a signal, with its replay (AC-1.8)", :aggregate_failures do
    groups = [ [ spec_file("k_spec.rb", "it('k') { Process.kill('KILL', Process.pid) }") ] ]

    expect(run_workers(groups).call).to be(false)
    expect(out.string).to include("Worker 1: killed by KILL")
    expect(out.string).to include("Worker 1: CI=true bin/rspec --seed 4242 --profile 10 k_spec.rb")
  end

  # rubocop:disable RSpec/ExampleLength -- the signal, the wait and the process checks are one scenario
  it "stops every worker on TERM and prints both replays (AC-1.10)", :aggregate_failures do
    groups = %w[s1 s2].map do |name|
      [ spec_file("#{name}_spec.rb", "it('sleeps') { File.write('#{name}.pid', Process.pid); sleep 60 }") ]
    end
    sender = Thread.new do
      sleep 0.1 until %w[s1.pid s2.pid].all? { |f| File.exist?(f) && !File.zero?(f) }
      Process.kill("TERM", Process.pid)
    end

    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    result = run_workers(groups).call
    sender.join

    expect(result).to be(false)
    expect(Process.clock_gettime(Process::CLOCK_MONOTONIC) - started).to be < 10 + 5
    %w[s1.pid s2.pid].each do |f|
      pid = File.read(f).to_i
      expect { Process.kill(0, pid) }.to raise_error(Errno::ESRCH)
    end
    expect(out.string).to include("Worker 1: CI=true").and include("Worker 2: CI=true")
  end
  # rubocop:enable RSpec/ExampleLength

  it "keeps each worker's lines contiguous (AC-1.9)", :aggregate_failures do
    body = "it('noisy') { 200.times { |i| $stdout.puts \"OUT %<n>s #{'%d'} \" % i; $stderr.puts \"ERR %<n>s #{'%d'} \" % i } }"
    groups = [ 1, 2 ].map { |n| [ spec_file("n#{n}_spec.rb", body.gsub("%<n>s", "w#{n}")) ] }

    run_workers(groups).call
    blocks = out.string.split(/^--- Worker \d \(\d+ files\) ---$/)[1..]

    expect(blocks.size).to eq(2)
    expect(blocks[0].scan(/(?:OUT|ERR) w(\d)/).flatten.uniq).to eq(%w[1])
    expect(blocks[1].scan(/(?:OUT|ERR) w(\d)/).flatten.uniq).to eq(%w[2])
    expect(blocks.sum { |b| b.scan(/^(?:OUT|ERR) /).size }).to eq(800)
  end

  it "gives workers 1, 2 and 3 the numbers '', '2' and '3', whatever the parent's first-is-1 (AC-1.13)", :aggregate_failures do
    groups = (1..3).map { |n| [ spec_file("w#{n}_spec.rb", "it('n') { File.write('w#{n}.num', ENV['TEST_ENV_NUMBER'].inspect) }") ] }

    old = ENV["PARALLEL_TEST_FIRST_IS_1"]
    ENV["PARALLEL_TEST_FIRST_IS_1"] = "true"
    begin
      expect(run_workers(groups).call).to be(true)
    ensure
      ENV["PARALLEL_TEST_FIRST_IS_1"] = old
    end

    expect((1..3).map { |n| File.read("w#{n}.num") }).to eq([ '""', '"2"', '"3"' ])
  end
end
