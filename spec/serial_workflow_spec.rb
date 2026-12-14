require "rails_helper"

# The workflows' shape for spec 093: four workers per RSpec shard, the cached libvips and ImageMagick install, and the
# weekly single-process run (decisions 7 and 8; AC-2.3, AC-3.3, AC-4.2, AC-5.3, AC-5.4). The workflow files are read as
# data, as spec/image_publishing_spec.rb reads ci.yml.
RSpec.describe "Spec 093 workflows", type: :model do
  let(:ci) { YAML.load_file(Rails.root.join(".github/workflows/ci.yml")) }
  let(:serial) { YAML.load_file(Rails.root.join(".github/workflows/serial.yml")) }
  let(:triggers) { serial[true] || serial["on"] } # Psych reads the YAML key `on` as true

  def uses(workflow) = workflow["jobs"].values.flat_map { |job| job["steps"].filter_map { |step| step["uses"] } }

  def pins(workflow) = uses(workflow).to_h { |line| line.split(" ").first.split("@") }

  describe "ci.yml's rspec job" do
    let(:job) { ci.dig("jobs", "rspec") }

    it "runs four workers in each of four shards", :aggregate_failures do
      expect(job.dig("env", "PARALLEL_TEST_PROCESSORS")).to eq("4")
      expect(job.dig("strategy", "matrix", "shard")).to eq([ 1, 2, 3, 4 ])
      expect(job.dig("strategy", "fail-fast")).to be(false)
      expect(job["steps"].filter_map { |step| step["run"] })
        .to include("bin/ci rspec ${{ matrix.shard }}/${{ strategy.job-total }}")
    end

    it "restores cached packages and falls back to the mirror with the #306 resolver check", :aggregate_failures do
      cache = job["steps"].find { |step| step["uses"].to_s.start_with?("actions/cache@") }
      install = job["steps"].find { |step| step["run"].to_s.include?("apt-get install") }

      expect(cache.dig("with", "path")).to eq("~/apt-archives")
      expect(cache.dig("with", "key")).to eq("apt-${{ runner.os }}-${{ env.ImageOS }}-${{ env.ImageVersion }}-libvips-imagemagick")
      expect(install["run"]).to include("apt-get install -y --no-install-recommends ~/apt-archives/*.deb", "getent hosts",
        "apt-get update", "libvips imagemagick", "~/apt-archives")
    end
  end

  describe "serial.yml" do
    let(:job) { serial.dig("jobs", "serial") }

    it "runs weekly or on demand, reads the repository only and times out at 30 minutes", :aggregate_failures do
      expect(triggers.keys).to contain_exactly("schedule", "workflow_dispatch")
      expect(triggers["schedule"]).to eq([ { "cron" => "0 6 * * 1" } ])
      expect(serial["permissions"]).to eq("contents" => "read")
      expect(serial["jobs"].keys).to eq([ "serial" ])
      expect(job["timeout-minutes"]).to eq(30)
    end

    it "runs bin/ci rspec serial, keeps screenshots-serial on failure and builds or publishes nothing", :aggregate_failures do
      upload = job["steps"].find { |step| step["uses"].to_s.start_with?("actions/upload-artifact@") }

      expect(job["steps"].filter_map { |step| step["run"] }).to include("bin/ci rspec serial")
      expect(upload["if"]).to eq("failure()")
      expect(upload.dig("with", "name")).to eq("screenshots-serial")
      expect(upload.dig("with", "path")).to eq(Pathname(Capybara.save_path).relative_path_from(Rails.root).to_s)
      expect(Rails.root.join(".github/workflows/serial.yml").read).not_to match(/docker|ghcr|bin\/kamal/i)
    end

    it "uses the same pinned actions as ci.yml, with the same install step", :aggregate_failures do
      expect(pins(serial)).to all(satisfy { |action, sha| pins(ci)[action] == sha })
      expect(job["steps"].select { |step| step["run"].to_s.include?("apt-get install") })
        .to eq(ci.dig("jobs", "rspec", "steps").select { |step| step["run"].to_s.include?("apt-get install") })
    end
  end

  it "has no workflow or push hook that runs bin/ci fast", :aggregate_failures do
    files = Dir[Rails.root.join(".github/workflows/*.yml").to_s] + [ Rails.root.join(".claude/hooks/pre_push_ci.rb").to_s ]
    expect(files.size).to be > 1
    files.each { |file| expect(File.read(file)).not_to include("bin/ci fast"), file }
  end
end
