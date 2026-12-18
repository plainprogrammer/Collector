require "rails_helper"
require "tmpdir"

# The workflows' shape for spec 093: four workers per RSpec shard, the cached libvips and ImageMagick install, and the
# weekly single-process run (decisions 7 and 8; AC-2.3, AC-3.3, AC-4.2, AC-5.3, AC-5.4). The workflow files are read as
# data, as spec/image_publishing_spec.rb reads app.yml.
RSpec.describe "Spec 093 workflows", type: :model do
  let(:ci) { YAML.load_file(RepositoryRoot.path(".github/workflows/app.yml")) }
  let(:serial) { YAML.load_file(RepositoryRoot.path(".github/workflows/serial.yml")) }
  let(:triggers) { serial[true] || serial["on"] } # Psych reads the YAML key `on` as true

  def uses(workflow) = workflow["jobs"].values.flat_map { |job| job["steps"].filter_map { |step| step["uses"] } }

  def pins(workflow) = uses(workflow).to_h { |line| line.split(" ").first.split("@") }

  describe "app.yml's rspec job" do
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
      expect(cache.dig("with", "key")).to eq("apt-${{ runner.os }}-${{ steps.runner-image.outputs.name }}-libvips-imagemagick")
      expect(install["run"]).to include("getent hosts", "apt-get update", "libvips imagemagick", "~/apt-archives")
    end

    # A runner image that ships both packages makes apt download nothing, so there is nothing to copy for the cache.
    it "passes a miss on which apt downloaded nothing (AC-5.4, the implementation review's M6)" do
      install = job["steps"].find { |step| step["run"].to_s.include?("apt-get install") }
      Dir.mktmpdir do |dir|
        archives = File.join(dir, "archives")
        FileUtils.mkdir_p([ File.join(dir, "bin"), archives ])
        %w[sudo getent].each { |name| File.write(File.join(dir, "bin", name), "#!/bin/sh\nexit 0\n", perm: 0o755) }
        script = install["run"].gsub("/var/cache/apt/archives", archives)
        env = { "HOME" => dir, "CACHE_HIT" => "false", "PATH" => "#{dir}/bin:#{ENV.fetch("PATH")}" }

        expect(system(env, "bash", "-e", "-c", script, out: File::NULL, err: File::NULL)).to be(true)
      end
    end

    # The `env` context holds only what the workflow sets, so `env.ImageOS` is empty there and the key named no image (run
    # 49659318733). The runner's variables are read in a shell, which stops the job when one is missing.
    it "names the runner image in the cache key from the shell's variables, before the restore", :aggregate_failures do
      image = job["steps"].index { |step| step["id"] == "runner-image" }
      cache = job["steps"].index { |step| step["uses"].to_s.start_with?("actions/cache@") }

      expect(image).to be < cache
      Dir.mktmpdir do |dir|
        output = File.join(dir, "output")
        run = ->(env) { system(env.merge("GITHUB_OUTPUT" => output), "bash", "-e", "-c", job["steps"][image]["run"], err: File::NULL) }
        expect(run.call("ImageOS" => "ubuntu24", "ImageVersion" => "20261201.1")).to be(true)
        expect(File.read(output)).to eq("name=ubuntu24-20261201.1\n")
        expect(run.call("ImageOS" => "ubuntu24", "ImageVersion" => nil)).to be(false)
      end
    end

    # Given the .deb paths, apt still fetched all 14 packages from the mirror (run 49431509080, attempt 2); placed in
    # apt's own archive directory, they count as downloaded (AC-5.3).
    it "installs a cache hit from apt's archive directory, by package name", :aggregate_failures do
      install = job["steps"].find { |step| step["run"].to_s.include?("apt-get install") }
      hit = install["run"][/\Aif .*?then\n/m]

      expect(hit).to include("sudo cp ~/apt-archives/*.deb /var/cache/apt/archives/",
        "apt-get install -y --no-install-recommends libvips imagemagick")
      expect(hit).not_to include("apt-get update")
      expect(install["run"]).not_to include("install -y --no-install-recommends ~/apt-archives/*.deb")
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
      expect(job["steps"].find { |step| step["run"] == "bin/ci rspec serial" }).to include("working-directory" => "app")
      expect(upload["if"]).to eq("failure()")
      expect(upload.dig("with", "name")).to eq("screenshots-serial")
      expect(upload.dig("with", "path")).to eq(Pathname(Capybara.save_path).relative_path_from(RepositoryRoot.dir).to_s)
      expect(RepositoryRoot.path(".github/workflows/serial.yml").read).not_to match(/docker|ghcr|bin\/kamal/i)
    end

    it "works in app/ with the root's Ruby version, and has no path filter (spec 095 AC-2.6)", :aggregate_failures do
      setup = job["steps"].find { |step| step["uses"].to_s.start_with?("ruby/setup-ruby@") }

      expect(setup["with"]).to include("working-directory" => "app", "ruby-version" => "${{ steps.ruby-version.outputs.ruby }}")
      expect(job["steps"].index { |step| step["id"] == "ruby-version" }).to be < job["steps"].index(setup)
      expect(triggers.values.grep(Hash).flat_map(&:keys)).not_to include("paths")
    end

    it "uses the same pinned actions as app.yml, with the same image, cache and install steps", :aggregate_failures do
      expect(pins(serial)).to all(satisfy { |action, sha| pins(ci)[action] == sha })
      cache_steps = ->(steps) { steps.select { |step| %w[runner-image apt-cache].include?(step["id"]) } }
      expect(cache_steps.call(job["steps"]).size).to eq(2)
      expect(cache_steps.call(job["steps"])).to eq(cache_steps.call(ci.dig("jobs", "rspec", "steps")))
      expect(job["steps"].select { |step| step["run"].to_s.include?("apt-get install") })
        .to eq(ci.dig("jobs", "rspec", "steps").select { |step| step["run"].to_s.include?("apt-get install") })
    end
  end

  it "has no workflow or push hook that runs bin/ci fast", :aggregate_failures do
    files = Dir[RepositoryRoot.path(".github/workflows").join("*.yml").to_s] + [ Rails.root.join(".claude/hooks/pre_push_ci.rb").to_s ]
    expect(files.size).to be > 1
    files.each { |file| expect(File.read(file)).not_to include("bin/ci fast"), file }
  end
end
