require "rails_helper"
require "tmpdir"
require Rails.root.join("lib/wyrms_hoard/ci_workers").to_s
require Rails.root.join("lib/wyrms_hoard/ci_shard").to_s

# Spec 093 decision 3 (W) and decision 5 (grouping).
RSpec.describe WyrmsHoard::CiWorkers do
  let(:spec_files) { Dir["spec/**/*_spec.rb"].sort }

  describe ".count" do
    it "treats an empty override as unset (controller ruling, Wave 1)" do
      expect(described_class.count(env: { "PARALLEL_TEST_PROCESSORS" => "" }, processors: 8)).to have_attributes(workers: 4, source: :default)
    end

    it "defaults to half the processors, at least 1 and at most 4 (AC-1.3)", :aggregate_failures do
      counts = [ 1, 2, 7, 8, 32 ].map { described_class.count(env: {}, processors: it) }

      expect(counts).to all(have_attributes(source: :default))
      expect(counts.map(&:workers)).to eq([ 1, 1, 3, 4, 4 ])
    end

    it "takes PARALLEL_TEST_PROCESSORS as given, within 1 to 16", :aggregate_failures do
      counts = %w[3 16].map { described_class.count(env: { "PARALLEL_TEST_PROCESSORS" => it }, processors: 8) }

      expect(counts.map(&:workers)).to eq([ 3, 16 ])
      expect(counts).to all(have_attributes(source: :PARALLEL_TEST_PROCESSORS))
    end

    it "rejects an override that isn't a whole number from 1 to 16", :aggregate_failures do
      [ "0", "17", "-1", "two", " 3" ].each do |value|
        expect { described_class.count(env: { "PARALLEL_TEST_PROCESSORS" => value }, processors: 8) }
          .to raise_error(described_class::Invalid, /PARALLEL_TEST_PROCESSORS.*1 to 16/)
      end
    end
  end

  describe ".available_processors" do
    def cpu_max(content)
      Dir.mktmpdir { |dir| path = File.join(dir, "cpu.max"); File.write(path, content); yield path }
    end

    it "lowers the count to the cgroup quota", :aggregate_failures do
      cpu_max("200000 100000\n") { |path| expect(described_class.available_processors(nprocessors: 32, cgroup_cpu_max: path)).to eq(2) }
      cpu_max("150000 100000\n") { |path| expect(described_class.available_processors(nprocessors: 32, cgroup_cpu_max: path)).to eq(2) }
      cpu_max("10000 100000\n") { |path| expect(described_class.available_processors(nprocessors: 32, cgroup_cpu_max: path)).to eq(1) }
    end

    it "keeps the logical count with no quota or no file", :aggregate_failures do
      cpu_max("max 100000\n") { |path| expect(described_class.available_processors(nprocessors: 32, cgroup_cpu_max: path)).to eq(32) }
      cpu_max("") { |path| expect(described_class.available_processors(nprocessors: 32, cgroup_cpu_max: path)).to eq(32) }
      expect(described_class.available_processors(nprocessors: 32, cgroup_cpu_max: "/nonexistent/cpu.max")).to eq(32)
    end
  end

  describe ".fast_files" do
    it "drops spec/system/ and keeps every other file", :aggregate_failures do
      fast = described_class.fast_files(spec_files)

      expect(fast.grep(%r{\Aspec/system/})).to be_empty
      expect(fast).to eq(spec_files.reject { it.start_with?("spec/system/") })
    end
  end

  describe ".groups" do
    let(:log) { WyrmsHoard::CiShard::RUNTIME_LOG }

    it "holds every file in exactly one group, none empty, with the log and without", :aggregate_failures do
      (1..4).each do |workers|
        [ log, "tmp/no_such_runtime_log.txt" ].each do |path|
          groups = described_class.groups(spec_files, workers: workers, log: path)

          expect(groups.flatten.sort).to eq(spec_files)
          expect(groups).to all(be_present)
          expect(groups.size).to be <= workers
        end
      end
    end

    it "splits a shard's files with nothing lost or repeated" do
      files = WyrmsHoard::CiShard.new(index: 2, total: 4).files

      expect(described_class.groups(files, workers: 4, log: log).flatten.sort).to eq(files.sort)
    end

    it "makes only as many groups as there are files" do
      expect(described_class.groups(spec_files.first(2), workers: 4, log: log).size).to eq(2)
    end
  end
end
