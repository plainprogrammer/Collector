require "rails_helper"
require "tmpdir"
require Rails.root.join("lib/collector/ci_lock").to_s

# Spec 093 decision 4's lock. Contract examples; T3 completes them.
RSpec.describe Collector::CiLock do
  it "takes a free lock and writes its process id and group (AC-1.12)" do
    Dir.mktmpdir("ci_lock") do |dir|
      path = File.join(dir, "ci.lock")
      lock = described_class.acquire!(path:, group: :rspec)

      expect(File.read(path)).to eq("#{Process.pid} rspec\n")
    ensure
      lock&.release
    end
  end
end
