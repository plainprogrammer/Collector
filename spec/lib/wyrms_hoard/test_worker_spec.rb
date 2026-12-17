require "rails_helper"
require Rails.root.join("lib/wyrms_hoard/test_worker").to_s

# Spec 093 decision 4's worker suffix.
RSpec.describe WyrmsHoard::TestWorker do
  it "gives worker 1 no suffix (AC-1.13)", :aggregate_failures do
    expect(described_class.suffix({})).to eq("")
    expect(described_class.suffix("TEST_ENV_NUMBER" => "")).to eq("")
    expect(described_class.suffix("TEST_ENV_NUMBER" => nil)).to eq("")
  end

  it "gives worker K its number, from 2 to 16", :aggregate_failures do
    expect(described_class.suffix("TEST_ENV_NUMBER" => "2")).to eq("2")
    expect(described_class.suffix("TEST_ENV_NUMBER" => "16")).to eq("16")
  end

  it "refuses any other value, naming TEST_ENV_NUMBER", :aggregate_failures do
    %w[1 0 17 x 02 -3 2x].each do |value|
      expect { described_class.suffix("TEST_ENV_NUMBER" => value) }
        .to raise_error(described_class::Invalid, /TEST_ENV_NUMBER/), value
    end
  end
end
