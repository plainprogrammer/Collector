require "rails_helper"
require "stringio"
require Rails.root.join("lib/collector/ci_worker_run").to_s

# Spec 093 decision 5's runner. Contract examples; T5 completes them.
RSpec.describe Collector::CiWorkerRun do
  it "returns true when every worker passes (AC-1.9)" do
    run = described_class.new(groups: [ [], [] ], seed: 1, out: StringIO.new, command: %w[true])

    expect(run.call).to be(true)
  end
end
