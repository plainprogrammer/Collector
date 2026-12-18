require "rails_helper"
require "yaml"
require Rails.root.join("lib/wyrms_hoard/push_scope").to_s

# File-shape checks for the image publishing flow (spec 012). The registry-side criteria are evidenced by
# workflow runs and podman output (docs/specs/012-ghcr-registry-publishing/verification.md).
RSpec.describe "Image publishing files" do
  describe ".dockerignore" do
    let(:rules) do
      Rails.root.join(".dockerignore").readlines(chomp: true).map(&:strip).reject { |l| l.empty? || l.start_with?("#") }
    end

    it "keeps development-only paths out of the build context (AC-6.1, FR-3)" do
      expect(rules).to include("/docs", "/spikes", "/spec", "/script", "/.claude", "/CLAUDE.md", "/.githooks",
                               "/orca.yaml", "/.worktreeinclude")
    end

    it "still keeps secrets and data out (AC-6.4)" do
      expect(rules).to include("/config/master.key", "/.env*", "/.kamal", "/storage/*")
    end

    it "keeps the GHCR cleanup command out of the image and the smoke test checks it (AC-5.2, FR-5)", :aggregate_failures do
      expect(rules).to include("/bin/ghcr-cleanup", "/lib/wyrms_hoard/ghcr_cleanup.rb")
      expect(Rails.root.join("bin/image-smoke").read).to include("bin/ghcr-cleanup lib/wyrms_hoard/ghcr_cleanup.rb")
    end

    it "keeps the backup smoke script out of the image, and the image smoke test checks it (spec 030 FR-9)", :aggregate_failures do
      expect(rules).to include("/bin/backup-smoke")
      expect(Rails.root.join("bin/image-smoke").read).to include("bin/backup-smoke")
    end

    it "keeps the CI tooling out of the image, and the image smoke test checks it (spec 035 Global constraints)", :aggregate_failures do
      tooling = %w[bin/ci config/ci.rb lib/wyrms_hoard/ci_groups.rb lib/wyrms_hoard/ci_shard.rb lib/wyrms_hoard/push_scope.rb
                  lib/wyrms_hoard/repository_layout.rb]
      absent = Rails.root.join("bin/image-smoke").read[/for path in (.+); do/, 1].split

      expect(rules).to include(*tooling.map { "/#{it}" })
      expect(absent).to include("lib/wyrms_hoard/ghcr_cleanup.rb", *tooling)
    end

    it "keeps YARD's output, cache, options, binstub and extension out of the image, and the image smoke test checks them (spec 054 Story 3)", :aggregate_failures do
      builders = %w[doc .yardoc .yardopts bin/yard]
      absent = Rails.root.join("bin/image-smoke").read[/for path in (.+); do/, 1].split

      expect(rules).to include(*builders.map { "/#{it}" })
      expect(absent).to include(*builders)
      # The extension lives in script/, which the rules and the smoke list already hold out (AC-3.2, AC-3.3).
      expect(rules).to include("/script")
      expect(absent).to include("script")
    end

    it "keeps the checkout's OCR engine out of the build context, so the image gets the copy its build fetches (issue #31)" do
      expect(rules).to include("/vendor/ocr")
    end
  end

  describe "Dockerfile" do
    let(:instructions) { Rails.root.join("Dockerfile").readlines(chomp: true).map(&:strip) }

    it "copies nothing from vendor/ with a wildcard, which would flatten its subdirectories (issue #31)", :aggregate_failures do
      expect(instructions.grep(/\ACOPY\s.*vendor\/\*/)).to be_empty
      expect(instructions).to include("COPY . .", "RUN bin/fetch-ocr-engine")
    end

    it "takes the build facts last in the final stage, after every COPY (spec 084 AC-3.1)", :aggregate_failures do
      final = instructions[instructions.rindex { it.start_with?("FROM ") }..]
      facts = %w[WYRMS_HOARD_VERSION WYRMS_HOARD_REVISION WYRMS_HOARD_SOURCE_URL]

      expect(final).to include(*facts.map { %(ARG #{it}="") })
      expect(final.index(%(ARG WYRMS_HOARD_VERSION=""))).to be > final.rindex { it.start_with?("COPY ") }
      expect(final.join("\n")).to include(*facts.map { %(#{it}="${#{it}}") })
    end
  end

  describe "bin/image-smoke" do
    it "checks that Active Storage variants use libvips without a warning (spec 014 AC-1.3, FR-2)" do
      expect(Rails.root.join("bin/image-smoke").read).to include(
        "bin/rails runner 'puts ActiveStorage.variant_transformer'", "requires the (ruby-vips gem|libvips library)",
        "ActiveStorage::Transformers::Vips")
    end

    it "fails an image with anything in /rails/vendor besides .keep, javascript and ocr (issue #31)" do
      expect(Rails.root.join("bin/image-smoke").read).to include("ls -A /rails/vendor", "grep -vxE '\\.keep|javascript|ocr'")
    end

    it "asserts the exact line catalog:status prints on a fresh instance, from captured output (AC-6.3, issue #19)", :aggregate_failures do
      script = Rails.root.join("bin/image-smoke").read
      expect(script).to include(%(catalog_status="$("$cli" exec "$name" bin/rails "catalog:status[mtg]" 2>&1)"),
                                %(grep -qxF "No mtg refresh runs yet." <<<"$catalog_status"))
      expect(script).not_to include('grep -q "mtg"')
    end

    it "asserts the line wyrms_hoard:user prints for a new admin, from captured output (AC-6.3, issue #19)", :aggregate_failures do
      script = Rails.root.join("bin/image-smoke").read
      expect(script).to include('"$name" bin/rails "wyrms_hoard:user[smoke@example.com]" 2>&1)"',
                                'grep -qxF "Created admin smoke@example.com." <<<"$user_task"')
      expect(script).not_to match(/\| *grep -q/)
    end

    it "fails an image that reports no version or no full revision, from captured output (spec 084 decision 7)", :aggregate_failures do
      script = Rails.root.join("bin/image-smoke").read
      expect(script).to include(%(version="$(trim "$("$cli" exec "$name" printenv WYRMS_HOARD_VERSION 2>/dev/null || true)")"),
                                %(revision="$(trim "$("$cli" exec "$name" printenv WYRMS_HOARD_REVISION 2>/dev/null || true)")"),
                                %(grep -qF "Wyrm&#39;s Hoard ${version} (${short}) is free software" <<<"$sign_in"))
      expect(script.scan("printenv").size).to eq(3) # the three named build facts and nothing else (spec 095 AC-5.3)
      expect(script).to include("WYRMS_HOARD_SOURCE_URL") # the failure message names all three build arguments
    end

    # The build context is app/, which has no LICENSE of its own unless one is copied there, so an image built from it
    # could ship without the licence text; this fails such an image (spec 095 AC-5.1).
    it "fails an image without the licence text, from captured output (spec 095 AC-5.1)", :aggregate_failures do
      script = Rails.root.join("bin/image-smoke").read
      expect(script).to include(
        %(licence_file="$("$cli" exec "$name" sh -c 'cat /rails/LICENSE' 2>&1)" || fail "the image has no /rails/LICENSE"),
        %(grep -qF 'GNU AFFERO GENERAL PUBLIC LICENSE' <<<"$licence_file" || fail "/rails/LICENSE is not the AGPL text"))
      expect(script.index("/rails/LICENSE")).to be < script.index("development-only paths and secrets must be absent")
      expect(script).not_to match(/\| *grep -q/)
    end

    it "fails an image whose source address is no https address, or with CI set doesn't end in /tree/<revision> (spec 095 AC-5.3)", :aggregate_failures do
      script = Rails.root.join("bin/image-smoke").read
      expect(script).to include(
        %(source_url="$(trim "$("$cli" exec "$name" printenv WYRMS_HOARD_SOURCE_URL 2>/dev/null || true)")"),
        %(grep -qE '^https://[^[:space:]]+$' <<<"$source_url" || fail),
        %(if [ -n "${CI:-}" ]; then),
        %([[ "$source_url" == */tree/"$revision" ]] || fail))
    end

    it "requests the licence page before any user exists and reads its list in the image, from captured output (spec 087 AC-6.1, AC-6.2)", :aggregate_failures do
      script = Rails.root.join("bin/image-smoke").read
      expect(script).to include(
        %([ "$(status /licences)" = "200" ] || fail "the licence page did not render before any user exists"),
        %(licences="$(curl -s "http://127.0.0.1:${port}/licences")" || fail "the licence page did not load"),
        %(for want in 'Third-party licences' 'c-licences__name">tesseract.js<' 'c-licences__name">turbo-rails<' 'c-licences__file">MIT-LICENSE<'; do),
        %(grep -qF "$want" <<<"$licences" || fail "the licence page lacks: ${want}"),
        %(if grep -qF 'c-licences__name">yard<' <<<"$licences"; then fail "the licence page lists yard, a development gem the image leaves out"; fi),
        %(grep -qF 'href="/licences"' <<<"$sign_in"))
      expect(script.index('status /licences')).to be < script.index("wyrms_hoard:user[smoke@example.com]") # no user exists yet
      expect(script).not_to match(/\| *grep -q/)
    end
  end

  describe "compose.yaml" do
    let(:compose) { Rails.root.join("compose.yaml") }
    let(:service) { YAML.load_file(compose).dig("services", "web") }

    it "pulls the published image by default, overridable with WYRMS_HOARD_IMAGE (AC-1.5, FR-4)", :aggregate_failures do
      expect(service["image"]).to eq("${WYRMS_HOARD_IMAGE:-ghcr.io/plainprogrammer/wyrmshoard:latest}")
      expect(service).not_to have_key("build")
      expect(compose.read).to match(/^# Optional: WYRMS_HOARD_IMAGE /)
    end

    it "keeps the rest of the service unchanged (FR-4)", :aggregate_failures do
      expect(service["ports"]).to eq([ "${WYRMS_HOARD_PORT:-3000}:8080" ])
      expect(service["volumes"]).to eq([ "wyrms_hoard_storage:/rails/storage" ])
      expect(service.dig("healthcheck", "test")).to eq([ "CMD", "curl", "-fsS", "http://localhost:8080/up" ])
      expect(service["environment"].keys).to contain_exactly(
        "SECRET_KEY_BASE", "SOLID_QUEUE_IN_PUMA", "HTTP_PORT", "WYRMS_HOARD_MTG_LANGUAGES", "WYRMS_HOARD_MTG_ART_MATCHING",
        "WYRMS_HOARD_PUBLIC_CATALOG", "WYRMS_HOARD_CURRENCY", "WYRMS_HOARD_HTTPS", "WYRMS_HOARD_TRUSTED_PROXIES")
    end

    it "passes the art matching setting to the container, empty unless it is set (spec 011 AC-1.3)" do
      expect(compose.read).to include('WYRMS_HOARD_MTG_ART_MATCHING: "${WYRMS_HOARD_MTG_ART_MATCHING:-}"')
    end

    it "passes the open catalog setting to the container, empty unless it is set (spec 023 AC-1.3)" do
      expect(compose.read).to include('WYRMS_HOARD_PUBLIC_CATALOG: "${WYRMS_HOARD_PUBLIC_CATALOG:-}"')
    end
  end

  describe "config/deploy.yml" do
    let(:deploy) { YAML.load_file(Rails.root.join("config/deploy.yml")) }

    it "deploys the published image from GHCR with active credentials (AC-5.1, AC-5.4, FR-5)", :aggregate_failures do
      expect(deploy["image"]).to eq("plainprogrammer/wyrmshoard")
      expect(deploy["registry"]).to eq("server" => "ghcr.io", "username" => "plainprogrammer",
                                       "password" => [ "KAMAL_REGISTRY_PASSWORD" ])
      expect(deploy.dig("builder", "arch")).to eq("amd64")
      expect(deploy.dig("servers", "web")).to eq([ "192.168.0.1" ])
    end

    it "offers art matching as a commented-out setting (spec 011 AC-1.3)" do
      expect(Rails.root.join("config/deploy.yml").read).to include("# WYRMS_HOARD_MTG_ART_MATCHING: true")
    end

    it "offers the open catalog as a commented-out setting (spec 023 AC-1.3)" do
      expect(Rails.root.join("config/deploy.yml").read).to include("# WYRMS_HOARD_PUBLIC_CATALOG: true")
    end

    it "has a backup alias and offers the backup directory as a commented-out volume (spec 030 decision 4)", :aggregate_failures do
      expect(deploy.dig("aliases", "backup")).to eq(%(app exec --reuse "bin/rails 'backup:create[/backups]'"))
      expect(deploy["volumes"]).to eq([ "wyrms_hoard_storage:/rails/storage" ])
      expect(Rails.root.join("config/deploy.yml").read).to include('# - "/srv/wyrms-hoard-backups:/backups"')
    end
  end

  describe ".github/workflows/app.yml" do
    let(:workflow) { YAML.load_file(RepositoryRoot.path(".github/workflows/app.yml")) }
    let(:triggers) { workflow[true] || workflow["on"] } # Psych reads the YAML key `on` as true
    let(:image_job) { workflow.dig("jobs", "image") }
    let(:publish_job) { workflow.dig("jobs", "publish") }
    let(:steps) { image_job["steps"] }

    def step(id) = steps.find { |candidate| candidate["id"] == id }

    it "runs on pull requests, pushes to main and release tags only (FR-1, AC-3.6)", :aggregate_failures do
      expect(triggers.keys).to contain_exactly("pull_request", "push")
      expect(triggers.dig("push", "branches")).to eq([ "main" ])
      expect(triggers.dig("push", "tags")).to eq([ "v[0-9]+.[0-9]+.[0-9]+", "v[0-9]+.[0-9]+.[0-9]+-*" ])
    end

    # GitHub doesn't evaluate path filters for a push of a tag ("Path filters are not evaluated for pushes of tags",
    # github/docs, data/reusables/actions/workflows/triggering-a-workflow-paths1.md), so the `paths` beside `tags` leave
    # the release tags running the whole workflow (spec 095 AC-2.4).
    it "keeps the release tags beside the path filter (spec 095 AC-2.4)", :aggregate_failures do
      expect(triggers["push"].keys).to contain_exactly("branches", "tags", "paths")
      expect(triggers.dig("push", "tags").size).to eq(2)
    end

    it "filters pull requests and pushes by the paths the app's CI reads (spec 095 AC-2.3, AC-4.8)", :aggregate_failures do
      expect(triggers.dig("pull_request", "paths")).to eq(WyrmsHoard::PushScope::APP_TRIGGERS)
      expect(triggers.dig("push", "paths")).to eq(WyrmsHoard::PushScope::APP_TRIGGERS)
    end

    it "runs every Ruby command in app/, with no workflow default to hide a step that doesn't (spec 095 AC-2.2)", :aggregate_failures do
      run_steps = workflow["jobs"].values.flat_map { |job| job["steps"] }.select { |candidate| candidate["run"].to_s.start_with?("bin/", "ruby script/") }

      expect(run_steps.size).to eq(5) # bin/ci checks, bin/ci rspec and the three smoke tests
      expect(run_steps).to all(include("working-directory" => "app"))
      expect(workflow).not_to have_key("defaults")
      expect(workflow["jobs"].values).to all(satisfy { |job| !job.key?("defaults") })
    end

    it "sets Ruby up in app/ from the root .ruby-version (spec 095 decision 6)", :aggregate_failures do
      workflow["jobs"].each_value do |job|
        job_steps = job["steps"]
        setups = job_steps.each_index.select { |index| job_steps[index]["uses"].to_s.start_with?("ruby/setup-ruby@") }
        setups.each do |index|
          reader = job_steps.index { |candidate| candidate["id"] == "ruby-version" }
          expect(reader).to be < index
          expect(job_steps[reader]).not_to have_key("working-directory")
          expect(job_steps[reader]["run"]).to include("tr -d '[:space:]' < .ruby-version", "$GITHUB_OUTPUT")
          expect(job_steps[index]["with"]).to include("working-directory" => "app", "ruby-version" => "${{ steps.ruby-version.outputs.ruby }}")
        end
      end
    end

    it "builds both images from the app's folder as the build context (spec 095 AC-2.2)", :aggregate_failures do
      expect(step("build").dig("with", "context")).to eq("app")
      expect(step("push").dig("with", "context")).to eq("app")
    end

    it "builds both architectures natively after bin/ci, then publishes (ADR 0010, FR-1)", :aggregate_failures do
      expect(image_job["needs"]).to eq("ci")
      expect(image_job["runs-on"]).to eq("${{ matrix.runner }}")
      expect(image_job.dig("strategy", "matrix", "include")).to contain_exactly(
        { "platform" => "linux/amd64", "runner" => "ubuntu-latest" },
        { "platform" => "linux/arm64", "runner" => "ubuntu-24.04-arm" })
      expect(publish_job["needs"]).to eq("image")
    end

    it "installs libvips and ImageMagick in each shard before bin/ci (spec 014 AC-2.3, FR-3; spec 035 AC-2.1)", :aggregate_failures do
      rspec_steps = workflow.dig("jobs", "rspec", "steps")
      install = rspec_steps.index { |candidate| candidate["run"].to_s.include?("apt-get install") }
      run = rspec_steps.index { |candidate| candidate["run"] == "bin/ci rspec ${{ matrix.shard }}/${{ strategy.job-total }}" }
      expect(install).not_to be_nil
      expect(rspec_steps[install]["run"].split).to include("libvips", "imagemagick")
      expect(run).not_to be_nil
      expect(install).to be < run
    end

    it "runs bin/ci checks, the RSpec shards and the ci job that gathers them before the image (spec 035 AC-2.1)", :aggregate_failures do
      jobs = workflow["jobs"]
      shards = jobs.dig("rspec", "strategy", "matrix", "shard")
      ci_commands = %r{(?:\A|[\s;&|/])(?:bin/(?:setup|rspec|rubocop|brakeman|bundler-audit|importmap)|script/upgrade/guard\.rb)\b}
      run_lines = %w[checks rspec ci].flat_map { |name| jobs.dig(name, "steps").filter_map { |candidate| candidate["run"] } }

      expect(jobs.dig("checks", "steps").filter_map { |candidate| candidate["run"] }).to include("bin/ci checks")
      expect(jobs.dig("rspec", "strategy", "fail-fast")).to be(false)
      expect(shards.size).to be >= 2
      expect(shards).to eq((1..shards.size).to_a)
      expect(jobs.dig("ci", "needs")).to eq(%w[checks rspec])
      expect(jobs.dig("ci", "if")).to eq("${{ !cancelled() }}")
      expect(jobs.dig("image", "needs")).to eq("ci")
      expect(run_lines).not_to include(a_string_matching(ci_commands))
    end

    it "uploads a failed shard's screenshots as screenshots-N from Capybara's save path (spec 035 AC-2.3)", :aggregate_failures do
      upload = workflow.dig("jobs", "rspec", "steps").find { |candidate| candidate["uses"].to_s.start_with?("actions/upload-artifact") }
      expect(upload["if"]).to eq("failure()")
      expect(upload.dig("with", "name")).to eq("screenshots-${{ matrix.shard }}")
      expect(upload.dig("with", "path")).to eq(Pathname(Capybara.save_path).relative_path_from(RepositoryRoot.dir).to_s)
    end

    it "grants packages: write only to the image and publish jobs (NFR Security; spec 035 Security)", :aggregate_failures do
      expect(workflow["permissions"]).to eq("contents" => "read")
      expect(image_job["permissions"]).to eq("contents" => "read", "packages" => "write")
      expect(publish_job["permissions"]).to eq("contents" => "read", "packages" => "write")
      expect(%w[checks rspec ci].map { |name| workflow.dig("jobs", name)&.key?("permissions") }).to eq([ false, false, false ])
    end

    it "never pushes from a pull request and caches only in Actions (AC-4.2, FR-1)", :aggregate_failures do
      expect(step("push")["if"]).to eq("github.event_name != 'pull_request'")
      expect(publish_job["if"]).to eq("github.event_name != 'pull_request'")
      expect(step("build")["with"]).to include("load" => true)
      expect(step("build")["with"]).not_to have_key("outputs")
      expect(step("build").dig("with", "cache-to")).to start_with("type=gha,")
      expect(step("push").dig("with", "outputs")).to include("push-by-digest=true", "push=true")
      expect(step("push")["with"]).not_to have_key("cache-to")
    end

    it "builds without attestations so a manifest list has two entries (AC-2.1)", :aggregate_failures do
      expect(step("build")["with"]).to include("provenance" => false, "sbom" => false)
      expect(step("push")["with"]).to include("provenance" => false, "sbom" => false)
    end

    it "smoke-tests each image between the build and the push (AC-4.3, AC-6.2)" do
      names = steps.map { |candidate| candidate["id"] || candidate["name"] }
      expect(names.index("Smoke test")).to be_between(names.index("build"), names.index("push")).exclusive
    end

    it "runs bin/backup-smoke after bin/image-smoke and before the push, on each architecture (spec 030 AC-5.3)", :aggregate_failures do
      names = steps.map { |candidate| candidate["id"] || candidate["name"] }
      backup = steps.find { |candidate| candidate["run"] == "bin/backup-smoke wyrms-hoard:smoke" }

      expect(backup).to be_present
      expect(names.index(backup["name"])).to be_between(names.index("Smoke test"), names.index("push")).exclusive
      expect(image_job.dig("strategy", "matrix", "include").size).to eq(2)
    end

    it "tags releases, main and SHAs per ADR 0009 (FR-2)", :aggregate_failures do
      rules = step("meta").dig("with", "tags").lines(chomp: true)
      expect(rules).to include("type=edge,branch=main", "type=sha,enable=${{ github.ref == 'refs/heads/main' }}")
      expect(rules).to include("type=semver,pattern={{version}}", "type=semver,pattern={{major}}.{{minor}}")
      expect(rules).to include("type=semver,pattern={{major}},enable=${{ !startsWith(github.ref, 'refs/tags/v0.') }}")
      expect(publish_job["steps"].find { |candidate| candidate["id"] == "meta" }.dig("with", "tags")).to eq(step("meta").dig("with", "tags"))
    end

    it "labels the licence and description explicitly (AC-3.5, FR-2)" do
      expect(step("meta").dig("with", "labels").lines(chomp: true)).to include(
        "org.opencontainers.image.licenses=AGPL-3.0",
        "org.opencontainers.image.description=Self-hostable, multi-tenant web app for tracking collectibles, " \
        "starting with Magic: The Gathering cards.")
    end

    it "passes the same build facts to both builds, pr-N on a pull request (spec 084 AC-3.2, AC-3.6)", :aggregate_failures do
      expected = <<~ARGS
        WYRMS_HOARD_VERSION=${{ steps.meta.outputs.version || format('pr-{0}', github.event.pull_request.number) }}
        WYRMS_HOARD_REVISION=${{ github.sha }}
        WYRMS_HOARD_SOURCE_URL=${{ github.server_url }}/${{ github.repository }}/tree/${{ github.sha }}
      ARGS
      expect(step("build").dig("with", "build-args")).to eq(expected)
      expect(step("push").dig("with", "build-args")).to eq(expected)
    end
  end

  describe ".github/workflows/ghcr-cleanup.yml" do
    let(:workflow) { YAML.load_file(RepositoryRoot.path(".github/workflows/ghcr-cleanup.yml")) }
    let(:triggers) { workflow[true] || workflow["on"] } # Psych reads the YAML key `on` as true

    def job(name) = workflow.dig("jobs", name)
    def command(name) = job(name)["steps"].find { |candidate| candidate["run"]&.start_with?("bin/ghcr-cleanup") }

    it "runs weekly and by hand, never on pushes or pull requests (AC-1.5, FR-4)", :aggregate_failures do
      expect(triggers.keys).to contain_exactly("schedule", "workflow_dispatch")
      expect(triggers["schedule"]).to eq([ { "cron" => "0 6 * * 0" } ])
      expect(triggers.dig("workflow_dispatch", "inputs", "dry_run")).to include("type" => "boolean", "default" => true)
    end

    it "dry-runs by hand by default, without packages: write (AC-4.2, FR-4)", :aggregate_failures do
      expect(job("dry-run")["if"]).to eq("github.event_name == 'workflow_dispatch' && inputs.dry_run")
      expect(job("dry-run")["permissions"]).to eq("contents" => "read", "packages" => "read")
      expect(command("dry-run")["run"]).to eq("bin/ghcr-cleanup")
    end

    it "deletes on the schedule or an unticked dry_run, the only job with packages: write (AC-1.5, FR-4)", :aggregate_failures do
      expect(job("delete")["if"])
        .to eq("github.event_name == 'schedule' || (github.event_name == 'workflow_dispatch' && !inputs.dry_run)")
      expect(job("delete")["permissions"]).to eq("contents" => "read", "packages" => "write")
      expect(command("delete")["run"]).to eq("bin/ghcr-cleanup --delete")
      expect(workflow["permissions"]).to eq("contents" => "read")
    end

    it "works in app/ with the root's Ruby version, and has no path filter (spec 095 AC-2.6)", :aggregate_failures do
      %w[dry-run delete].each do |name|
        job_steps = job(name)["steps"]
        setup = job_steps.find { |candidate| candidate["uses"].to_s.start_with?("ruby/setup-ruby@") }

        expect(command(name)).to include("working-directory" => "app")
        expect(setup["with"]).to include("working-directory" => "app", "ruby-version" => "${{ steps.ruby-version.outputs.ruby }}")
        expect(job_steps.index { |candidate| candidate["id"] == "ruby-version" }).to be < job_steps.index(setup)
      end
      expect(triggers.keys).not_to include("push", "pull_request")
    end

    it "passes the workflow token as GH_TOKEN and uses only GitHub's or app.yml's actions (FR-4, NFR Security)", :aggregate_failures do
      expect(%w[dry-run delete].map { |name| command(name).dig("env", "GH_TOKEN") }).to all(eq("${{ secrets.GITHUB_TOKEN }}"))
      uses = workflow["jobs"].values.flat_map { |each_job| each_job["steps"].filter_map { |candidate| candidate["uses"] } }
      expect(uses).to all(start_with("actions/").or(start_with("ruby/setup-ruby@")))
    end
  end
end
