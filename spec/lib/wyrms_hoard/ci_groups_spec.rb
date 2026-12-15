require "rails_helper"
require Rails.root.join("lib/wyrms_hoard/ci_groups").to_s

RSpec.describe WyrmsHoard::CiGroups do
  describe ".parse" do
    it "selects every step without an argument (decision 4)" do
      expect(described_class.parse([])).to have_attributes(group: :all, index: nil, total: nil)
    end

    it "selects the checks without RSpec (decision 4)" do
      expect(described_class.parse([ "checks" ])).to have_attributes(group: :checks, index: nil, total: nil)
    end

    it "selects the whole suite, with no shard (decision 4)" do
      expect(described_class.parse([ "rspec" ])).to have_attributes(group: :rspec, index: nil, total: nil)
    end

    it "selects one shard of the suite (decision 4)" do
      expect(described_class.parse([ "rspec", "2/4" ])).to have_attributes(group: :rspec, index: 2, total: 4)
    end

    it "selects the whole suite in one process (spec 093 decision 2)" do
      expect(described_class.parse([ "rspec", "serial" ])).to have_attributes(group: :serial, index: nil, total: nil)
    end

    it "selects the fast tier (spec 093 decision 2)" do
      expect(described_class.parse([ "fast" ])).to have_attributes(group: :fast, index: nil, total: nil)
    end

    [ [ "rspec", "5/4" ], [ "rspec", "0/4" ], [ "rspec", "1/0" ], [ "rspec", "a/b" ],
      [ "lint" ], [ "checks", "1/2" ], [ "rspec", "1/2", "x" ],
      [ "rspec", "serial", "1/4" ], [ "fast", "1/4" ], [ "serial" ] ].each do |argv|
      it "refuses #{argv.join(' ').inspect} and names the accepted forms (AC-1.6)", :aggregate_failures do
        expect { described_class.parse(argv) }.to raise_error(described_class::Unknown) do |error|
          expect(error.message).to include(*described_class::FORMS)
          expect(described_class::FORMS.size).to eq(6)
        end
      end
    end
  end
end
