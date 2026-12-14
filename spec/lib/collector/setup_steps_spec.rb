require "rails_helper"
require Rails.root.join("lib/collector/setup_steps").to_s

# Spec 093 decision 8's `bin/setup --ci`. Contract examples; T6 completes them.
RSpec.describe Collector::SetupSteps do
  it "prepares no database with --ci (AC-5.1)" do
    expect(described_class.database_commands([ "--skip-server", "--ci" ])).to eq([])
  end
end
