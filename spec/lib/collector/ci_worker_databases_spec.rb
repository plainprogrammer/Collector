require "rails_helper"
require "tmpdir"
require Rails.root.join("lib/collector/ci_worker_databases").to_s

# Spec 093 decision 4's database copies. Contract examples; T7 completes them.
RSpec.describe Collector::CiWorkerDatabases do
  it "copies nothing for one worker (AC-1.11)" do
    Dir.mktmpdir("ci_worker_databases") do |root|
      expect(described_class.copy(workers: 1, root:)).to eq([])
    end
  end
end
