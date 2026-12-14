require "rails_helper"
require Rails.root.join("lib/collector/ci_workers").to_s

# Spec 093 decision 3 (W) and decision 5 (grouping). Contract examples; T2 completes them.
RSpec.describe Collector::CiWorkers do
  describe ".count" do
    it "defaults to half the processors, at least 1 and at most 4 (AC-1.3)", :aggregate_failures do
      counts = [ 1, 2, 7, 8, 32 ].map { described_class.count(env: {}, processors: it) }

      expect(counts).to all(have_attributes(source: :default))
      expect(counts.map(&:workers)).to eq([ 1, 1, 3, 4, 4 ])
    end
  end
end
