require "rails_helper"
require Rails.root.join("lib/collector/test_worker").to_s

# Spec 093 decision 4's worker suffix. Contract examples; T4 completes them.
RSpec.describe Collector::TestWorker do
  it "gives worker 1 no suffix (AC-1.13)", :aggregate_failures do
    expect(described_class.suffix({})).to eq("")
    expect(described_class.suffix("TEST_ENV_NUMBER" => "")).to eq("")
  end
end
