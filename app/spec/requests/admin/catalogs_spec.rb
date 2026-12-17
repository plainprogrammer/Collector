require "rails_helper"

RSpec.describe "Admin catalog page", :solid_queue, type: :request do
  let(:admin) { create(:admin) }

  def page = Nokogiri::HTML5(response.body)

  def panel(collectible_type = "mtg") = page.at_css("#catalog_#{collectible_type}")

  def section(key, collectible_type = "mtg") = page.at_css("##{collectible_type}_#{key}")

  # The node's text as a reader meets it: every piece of text, in order, a space apart.
  def text(node) = node.xpath(".//text()").map(&:text).join(" ").squish

  def start(operation, collectible_type: "mtg") = post admin_catalog_operation_starts_path, params: { collectible_type:, operation: }

  def running(**attributes) = create(:catalog_refresh_run, :running, **attributes)

  context "when signed in as an admin" do
    before { sign_in_as(admin) }

    describe "a catalog that isn't loaded (spec 015 Story 1)" do
      it "says so, with the languages, and makes the refresh the primary action (AC-1.4)", :aggregate_failures do
        get admin_catalog_path

        expect(text(panel.at_css(".c-empty"))).to eq("No cards are loaded yet. The first refresh downloads the source's " \
          "card data and may take several minutes. Languages: EN.")
        expect(section("refresh").at_css("button").to_h).to include("class" => "c-btn c-btn--primary")
        expect(section("refresh").at_css("button")["disabled"]).to be_nil
        expect(page.at_css("[data-controller~='poll']")).to be_nil
      end

      it "drops the empty state once a refresh is in flight" do
        queue_job(Catalog::RefreshJob, "mtg", "manual")

        get admin_catalog_path

        expect(panel.at_css(".c-empty")).to be_nil
      end
    end

    describe "the panel (Story 5)" do
      it "shows the type's title, cards, last applied refresh and next scheduled one (AC-5.1, AC-5.5)", :aggregate_failures do
        create(:catalog_entry)
        create(:catalog_entry, :retired)
        create(:catalog_refresh_run, source_version: "default-cards-7", finished_at: Time.utc(2026, 10, 5, 3, 20))
        SolidQueue::RecurringTask.create!(key: "refresh_mtg_catalog", class_name: "Catalog::RefreshJob",
          arguments: %w[mtg scheduled], schedule: "every monday at 3:15am", static: true)

        travel_to(Time.utc(2026, 10, 9, 12)) { get admin_catalog_path }

        expect(text(panel.at_css("h2"))).to eq("Magic: The Gathering")
        expect(text(panel.at_css(".c-details"))).to eq("Cards 1 Last applied refresh 5 Oct 2026 03:20 UTC default-cards-7 " \
          "Next scheduled refresh 12 Oct 2026 03:15 UTC")
        expect(section("refresh").at_css("button")["class"]).to eq("c-btn c-btn--secondary")
      end

      it "says when no refresh is scheduled, as in development (AC-5.5)" do
        get admin_catalog_path

        expect(text(panel.at_css(".c-details"))).to end_with("Next scheduled refresh Not scheduled")
      end

      it "lists the 5 most recent runs with their trigger, status and outcome (AC-5.1)", :aggregate_failures do
        travel_to Time.utc(2026, 10, 9, 3, 25)
        6.times { |n| create(:catalog_refresh_run, started_at: (n + 2).days.ago, seen_count: 100, updated_count: n) }
        create(:catalog_refresh_run, status: "skipped", message: "already running", trigger: "manual", started_at: Time.utc(2026, 10, 9, 3, 15))

        get admin_catalog_path

        rows = panel.css(".c-runs li").map { |row| text(row) }
        expect(rows.size).to eq(5)
        expect(rows.first).to eq("9 Oct 2026 03:15 UTC manual · skipped already running")
        expect(rows.second).to end_with("scheduled · applied 100 seen · 0 changed")
      end

      it "says why a listed run failed in plain words, not its error (issue #84)" do
        create(:catalog_refresh_run, status: "failed", message: "SQLite3::BusyException: database is locked")

        get admin_catalog_path

        expect(text(panel.at_css(".c-runs li")))
          .to end_with("scheduled · failed The database was busy and didn't answer in time. This usually passes by itself.")
      end

      it "shows a second type with its own title and extra operation, and starts it (AC-5.3)", :aggregate_failures, :other_catalog do
        get admin_catalog_path

        expect(page.css(".c-panel h2").map { |title| text(title) }).to eq([ "Magic: The Gathering", "Pocket Monsters" ])
        expect(text(section("price_sync", "other"))).to eq("Price sync Sync prices Never synced. 25% 1 of 4 prices")
        expect(section("price_sync", "other").at_css("progress").to_h).to include("value" => "25", "max" => "100", "aria-label" => "Prices")

        start("price_sync", collectible_type: "other")
        expect(flash[:notice]).to eq("Price sync queued.")
        expect(SolidQueue::Job.sole).to have_attributes(class_name: "OtherCatalogJob")
      end

      it "shows only the refresh for a type whose source adds nothing (AC-5.2)" do
        Catalog.sources["plain"] = "FakeCatalogSource"
        get admin_catalog_path
        expect(panel("plain").css(".c-operation__title").map { |title| text(title) }).to eq([ "Refresh" ])
      ensure
        Catalog.sources.delete("plain")
      end
    end

    describe "starting a refresh (Story 2)" do
      it "queues one manual refresh and says so; the panel shows it queued and the page polls (AC-2.1, AC-2.2)", :aggregate_failures do
        start("refresh")

        expect(response).to redirect_to(admin_catalog_path).and have_http_status(:see_other)
        expect(SolidQueue::Job.sole.arguments["arguments"]).to eq(%w[mtg manual])
        follow_redirect!
        expect(text(page.at_css("#status"))).to eq("Refresh queued.")
        expect(text(section("refresh").at_css(".c-operation__summary"))).to eq("Queued.")
        expect(section("refresh").at_css("button")["disabled"]).to be_present
        expect(page.at_css("main")["data-controller"]).to eq("poll")
      end

      it "queues nothing more while one is queued or running, whoever queued it (AC-2.3)", :aggregate_failures do
        queue_job(Catalog::RefreshJob, "mtg", "scheduled")

        start("refresh")

        expect(response).to redirect_to(admin_catalog_path)
        expect(flash[:notice]).to eq("A refresh is already queued or running.")
        expect(SolidQueue::Job.count).to eq(1)
      end

      it "answers 404 for an unknown type or operation, queuing nothing (AC-5.6)", :aggregate_failures do
        start("refresh", collectible_type: "pokemon")
        expect(response).to have_http_status(:not_found)
        start("art_index_rebuild")
        expect(response).to have_http_status(:not_found)
        start("constantize")
        expect(response).to have_http_status(:not_found)
        expect(SolidQueue::Job.count).to eq(0)
      end
    end

    describe "a running refresh (Stories 2 and 3)" do
      it "lists the stages, the download in megabytes with its bar, and when it started (AC-2.4, AC-2.5)", :aggregate_failures do
        travel_to(Time.utc(2026, 10, 9, 3, 17)) do
          running(stage: "download", stage_done: 41_200_000, stage_total: 82_400_000, started_at: Time.utc(2026, 10, 9, 3, 15))
          get admin_catalog_path
        end

        refresh = section("refresh")
        expect(text(refresh.at_css(".c-operation__summary"))).to eq("Running.")
        expect(refresh.css(".c-stages__stage").map { |stage| text(stage) }).to eq([ "Download In progress 50% 39.3 MB of 78.6 MB",
          "Sync cards Waiting", "Retire missing cards Waiting", "Rebuild name index Waiting" ])
        expect(refresh.at_css("[aria-current='step'] progress").to_h).to include("value" => "50", "aria-label" => "Download")
        expect(text(refresh.at_css(".c-details"))).to eq("Started 9 Oct 2026 03:15 UTC Trigger manual " \
          "Last progress 9 Oct 2026 03:15 UTC (2 minutes ago)")
        expect(refresh.at_css("button")["disabled"]).to be_present
      end

      it "shows the share of the file read and the counts while syncing (AC-2.6)" do
        running(stage: "sync", stage_done: 61, stage_total: 100, seen_count: 66_140, inserted_count: 18, updated_count: 312)

        get admin_catalog_path

        expect(text(section("refresh").at_css("[aria-current='step']")))
          .to eq("Sync cards In progress 61% 66,140 seen · 18 inserted · 312 updated")
      end

      it "marks a stage without a percentage current in words alone (AC-2.7, AC-2.8)", :aggregate_failures do
        running(stage: "index")

        get admin_catalog_path

        expect(text(section("refresh").at_css("[aria-current='step']"))).to eq("Rebuild name index In progress")
        expect(section("refresh").at_css("progress")).to be_nil
      end

      it "shows a run with no progress for 15 minutes as interrupted, and lets a refresh start (AC-3.2)", :aggregate_failures do
        running(stage: "sync", started_at: 1.hour.ago, heartbeat_at: 20.minutes.ago, job_id: "job-1")

        get admin_catalog_path

        expect(text(section("refresh").at_css(".c-operation__summary"))).to eq("Interrupted while syncing cards.")
        expect(section("refresh").css(".c-stages__state").map { |state| text(state) }).to eq([ "Done", "Stopped here", "Waiting", "Waiting" ])
        expect(section("refresh").at_css("button")["disabled"]).to be_nil
        expect(text(panel.at_css(".c-runs li"))).to include("manual · interrupted")
        expect(page.at_css("[data-controller~='poll']")).to be_nil
      end

      # After a crash the queue fails the job its worker died holding, and nothing closes the run (issue #60).
      it "shows a running run whose job the queue has failed as interrupted at once, with its failed job", :aggregate_failures do
        job = fail_job(claim_job(queue_job(Catalog::RefreshJob, "mtg", "manual")), SolidQueue::Processes::ProcessPrunedError.new(6.minutes.ago))
        running(stage: "sync", started_at: 8.minutes.ago, heartbeat_at: 7.minutes.ago, job_id: job.active_job_id)

        get admin_catalog_path

        expect(text(section("refresh").at_css(".c-operation__summary"))).to eq("Interrupted while syncing cards.")
        expect(section("refresh").css(".c-stages__state").map { |state| text(state) }).to eq([ "Done", "Stopped here", "Waiting", "Waiting" ])
        expect(section("refresh").at_css("a")["href"]).to eq(admin_jobs_path(status: "failed"))
        expect(section("refresh").at_css("button")["disabled"]).to be_nil
        expect(text(panel.at_css(".c-runs li"))).to include("manual · interrupted")
        expect(page.at_css("[data-controller~='poll']")).to be_nil
      end

      # The queue also fails the job of a worker it lost sight of (a suspended host) that then carries on.
      it "keeps a run whose job the queue has failed running, and polling, while it recorded progress in the last 2 minutes", :aggregate_failures do
        job = fail_job(claim_job(queue_job(Catalog::RefreshJob, "mtg", "manual")), SolidQueue::Processes::ProcessPrunedError.new(6.minutes.ago))
        running(stage: "sync", started_at: 8.minutes.ago, heartbeat_at: 30.seconds.ago, job_id: job.active_job_id)

        get admin_catalog_path

        expect(text(section("refresh").at_css(".c-operation__summary"))).to eq("Running.")
        expect(section("refresh").at_css("a")).to be_nil
        expect(section("refresh").at_css("button")["disabled"]).to be_present
        expect(text(panel.at_css(".c-runs li"))).to include("manual · running")
        expect(page.at_css("main")["data-controller"]).to eq("poll")
      end

      it "queues a refresh started while the crashed run is still marked running, and shows it queued (AC-2.1, AC-2.2)", :aggregate_failures do
        job = fail_job(claim_job(queue_job(Catalog::RefreshJob, "mtg", "manual")))
        running(stage: "sync", started_at: 8.minutes.ago, heartbeat_at: 7.minutes.ago, job_id: job.active_job_id)

        expect { start("refresh") }.to change(SolidQueue::Job, :count).by(1)
        expect(flash[:notice]).to eq("Refresh queued.")
        follow_redirect!
        expect(text(section("refresh").at_css(".c-operation__summary"))).to eq("Queued.")
        expect(section("refresh").at_css(".c-stages")).to be_nil
        expect(section("refresh").at_css("button")["disabled"]).to be_present
        expect(text(panel.at_css(".c-runs li"))).to include("manual · interrupted")
        expect(page.at_css("main")["data-controller"]).to eq("poll")
      end

      it "keeps the crashed run interrupted once its failed job is discarded, and lets a refresh start", :aggregate_failures do
        job = fail_job(claim_job(queue_job(Catalog::RefreshJob, "mtg", "manual")))
        running(stage: "sync", started_at: 8.minutes.ago, heartbeat_at: 7.minutes.ago, job_id: job.active_job_id)
        post admin_job_discard_path(job.id)

        get admin_catalog_path

        expect(text(section("refresh").at_css(".c-operation__summary"))).to eq("Interrupted while syncing cards.")
        expect(section("refresh").at_css("a")).to be_nil
        expect(section("refresh").at_css("button")["disabled"]).to be_nil
        expect(text(panel.at_css(".c-runs li"))).to include("manual · interrupted")
        expect(page.at_css("[data-controller~='poll']")).to be_nil
        expect { start("refresh") }.to change(SolidQueue::Job, :count).by(1)
      end

      it "shows it as running with the minutes while a worker still holds its job (AC-3.6)", :aggregate_failures do
        running(stage: "sync", started_at: 1.hour.ago, heartbeat_at: 20.minutes.ago, job_id: "job-1")
        claim_job(queue_job(Catalog::RefreshJob, "mtg", "manual")).update!(active_job_id: "job-1")

        get admin_catalog_path

        expect(text(section("refresh").at_css(".c-operation__summary"))).to eq("Running, no progress for 20 minutes.")
        expect(section("refresh").at_css("button")["disabled"]).to be_present
        expect(text(panel.at_css(".c-runs li"))).to include("manual · running (no progress for 20 minutes)")
      end
    end

    describe "a refresh that ended (Stories 2 and 3)" do
      it "shows an applied run's counts, version and finish time (AC-2.13)", :aggregate_failures do
        create(:catalog_refresh_run, source_version: "default-cards-7", seen_count: 106_636, updated_count: 12,
          started_at: Time.utc(2026, 10, 5, 3, 15), finished_at: Time.utc(2026, 10, 5, 3, 20))

        get admin_catalog_path

        expect(text(section("refresh"))).to eq("Refresh Refresh now Applied. Started 5 Oct 2026 03:15 UTC Trigger scheduled " \
          "Finished 5 Oct 2026 03:20 UTC Source version default-cards-7 " \
          "Counts 106,636 seen · 0 inserted · 12 updated · 0 retired · 0 restored · 0 malformed")
      end

      it "shows a skipped run with its message (AC-2.14)" do
        create(:catalog_refresh_run, status: "skipped", message: "default-cards-7 already applied")

        get admin_catalog_path

        expect(text(section("refresh").at_css(".c-operation__summary"))).to eq("Skipped: default-cards-7 already applied.")
      end

      it "shows a failed run's stage and why, with its error as the detail, and links to its failed job (AC-3.1, issue #84)",
        :aggregate_failures do
        create(:catalog_refresh_run, status: "failed", stage: "sync", message: "Catalog::Sources::Error: no valid records (3 malformed)")
        fail_job(queue_job(Catalog::RefreshJob, "mtg", "manual"))

        get admin_catalog_path

        expect(text(section("refresh").at_css(".c-operation__summary")))
          .to eq("Failed while syncing cards. An unexpected error stopped it.")
        expect(text(section("refresh").at_css(".c-details")))
          .to end_with("Technical detail Catalog::Sources::Error: no valid records (3 malformed)")
        expect(section("refresh").at_css("a")["href"]).to eq(admin_jobs_path(status: "failed"))
        expect(section("refresh").at_css("button")["disabled"]).to be_nil
      end

      # End to end: the client's error, the job's retry and the page (issue #81). 45 seconds on from 03:15:20.
      it "shows a refresh that a 429 with no Retry-After turned away as queued to retry, with its time", :aggregate_failures do
        stub_request(:get, "https://api.scryfall.com/bulk-data").to_return(status: 429)
        travel_to(Time.utc(2026, 10, 9, 3, 15, 20)) do
          Catalog::RefreshJob.perform_now("mtg", "manual")
          get admin_catalog_path
        end

        refresh = section("refresh")
        expect(text(refresh.at_css(".c-operation__summary")))
          .to eq("Queued to retry. The last run failed while downloading. #{Catalog::FailureReason::REASONS.fetch("Catalog::Sources::RateLimitedError")}")
        expect(text(refresh.at_css(".c-details"))).to start_with("Retrying at 9 Oct 2026 03:16 UTC")
        expect(text(refresh.at_css(".c-details"))).to end_with("Technical detail Catalog::Sources::RateLimitedError: " \
          "GET https://api.scryfall.com/bulk-data returned 429 with no usable Retry-After; Scryfall limits access for " \
          "30 seconds after a 429, so the client doesn't ask again in this call")
        expect(refresh.at_css("a")).to be_nil
        expect(refresh.at_css("button")["disabled"]).to be_present
      end

      it "shows a failed run whose job waits to retry as queued, without the failed link (AC-3.7)", :aggregate_failures do
        travel_to(Time.utc(2026, 10, 9, 3, 15)) do
          job = queue_job(Catalog::RefreshJob, "mtg", "manual", wait: 3.minutes)
          create(:catalog_refresh_run, status: "failed", stage: "download", message: "Catalog::Sources::TransientError: 503", job_id: job.active_job_id)
          get admin_catalog_path
        end

        refresh = section("refresh")
        expect(text(refresh.at_css(".c-operation__summary")))
          .to eq("Queued to retry. The last run failed while downloading. #{Catalog::FailureReason::REASONS.fetch("Catalog::Sources::TransientError")}")
        expect(text(refresh.at_css(".c-details"))).to start_with("Retrying at 9 Oct 2026 03:18 UTC")
        expect(refresh.at_css("a")).to be_nil
        expect(refresh.at_css("button")["disabled"]).to be_present
      end
    end

    describe "the art index (Story 4)" do
      it "says art matching is off, with the setting and no button (AC-4.6)", :aggregate_failures do
        get admin_catalog_path

        expect(text(section("art_index"))).to eq("Art index Art matching is off. Set WYRMS_HOARD_MTG_ART_MATCHING=true to turn it on.")
        expect(section("art_index").at_css("button")).to be_nil
      end

      it "needs the catalog refreshed first: a disabled button, and a refused start (AC-4.5)", :aggregate_failures, :art_matching do
        get admin_catalog_path
        expect(text(section("art_index"))).to eq("Art index Build art index Refresh the catalog first: the art index is built from its cards.")
        expect(section("art_index").at_css("button")["disabled"]).to be_present

        start("art_index")
        expect(flash[:alert]).to eq("Refresh the catalog first: the art index is built from its cards.")
        expect(SolidQueue::Job.count).to eq(0)
      end

      it "queues one build, shows it queued, and refuses a second (AC-4.3, AC-4.4)", :aggregate_failures, :art_matching do
        create(:catalog_refresh_run)

        start("art_index")
        expect(flash[:notice]).to eq("Art index build queued.")
        follow_redirect!
        expect(text(section("art_index").at_css(".c-operation__summary"))).to eq("Queued.")
        expect(section("art_index").at_css("button")["disabled"]).to be_present

        start("art_index")
        expect(flash[:notice]).to eq("An art index build is already queued or running.")
        expect(SolidQueue::Job.where(class_name: "MTG::Art::BuildJob").count).to eq(1)
      end

      it "shows a running build's bar, counts and heartbeat (AC-4.2)", :aggregate_failures, :art_matching do
        create(:catalog_refresh_run)
        create(:mtg_art_build, status: "running", finished_at: nil, started_at: Time.utc(2026, 10, 9, 3, 0),
          heartbeat_at: 20.seconds.ago, total_count: 31_904, fingerprinted_count: 7_976, fetched_count: 1_200, failed_count: 3)

        get admin_catalog_path

        expect(text(section("art_index"))).to start_with("Art index Build art index Building. 25% 7,976 of 31,904 artworks fingerprinted " \
          "Started 9 Oct 2026 03:00 UTC Images fetched 1,200 Failed images 3 Last heartbeat")
        expect(section("art_index").at_css("progress")["aria-label"]).to eq("Artworks fingerprinted")
        expect(page.at_css("main")["data-controller"]).to eq("poll")
      end

      # After a crash the queue fails the job its worker died holding, and nothing closes the build (issue #73).
      it "shows a running build whose job the queue has failed as interrupted before it goes stale, and lets a build start", :aggregate_failures, :art_matching do
        create(:catalog_refresh_run)
        job = fail_job(claim_job(queue_job(MTG::Art::BuildJob)), SolidQueue::Processes::ProcessPrunedError.new(6.minutes.ago))
        create(:mtg_art_build, status: "running", finished_at: nil, started_at: 8.minutes.ago, heartbeat_at: 7.minutes.ago,
          job_id: job.active_job_id, total_count: 31_904, fingerprinted_count: 7_976)

        get admin_catalog_path

        expect(text(section("art_index"))).to start_with("Art index Build art index Interrupted. Build it again to carry on from where it " \
          "stopped. See its failed job 25% 7,976 of 31,904 artworks fingerprinted")
        expect(section("art_index").at_css("a")["href"]).to eq(admin_jobs_path(status: "failed"))
        expect(section("art_index").at_css("button")["disabled"]).to be_nil
        expect(page.at_css("[data-controller~='poll']")).to be_nil
        expect { start("art_index") }.to change(SolidQueue::Job, :count).by(1)
        expect(flash[:notice]).to eq("Art index build queued.")
        follow_redirect!
        expect(text(section("art_index"))).to eq("Art index Build art index Queued.")
        expect(page.at_css("main")["data-controller"]).to eq("poll")
      end

      # The queue also fails the job of a worker it lost sight of (a suspended host) that then carries on.
      it "keeps a build whose job the queue has failed building, and polling, while it beat in the last 2 minutes", :aggregate_failures, :art_matching do
        create(:catalog_refresh_run)
        job = fail_job(claim_job(queue_job(MTG::Art::BuildJob)), SolidQueue::Processes::ProcessPrunedError.new(6.minutes.ago))
        create(:mtg_art_build, status: "running", finished_at: nil, started_at: 8.minutes.ago, heartbeat_at: 30.seconds.ago, job_id: job.active_job_id)

        get admin_catalog_path

        expect(text(section("art_index").at_css(".c-operation__summary"))).to eq("Building.")
        expect(section("art_index").at_css("button")["disabled"]).to be_present
        expect(page.at_css("main")["data-controller"]).to eq("poll")
      end

      # A hung build: its worker still holds the job, so nothing can be started and there is nothing failed to see (issue #79).
      it "shows a build whose heartbeat stopped while a worker holds its job as stalled, disabled and polling", :aggregate_failures, :art_matching do
        create(:catalog_refresh_run)
        job = claim_job(queue_job(MTG::Art::BuildJob))
        create(:mtg_art_build, status: "running", finished_at: nil, started_at: 1.hour.ago, heartbeat_at: 11.minutes.ago,
          job_id: job.active_job_id, total_count: 31_904, fingerprinted_count: 7_976)

        get admin_catalog_path

        expect(text(section("art_index"))).to start_with("Art index Build art index Building, no heartbeat for 11 minutes. If it stays that " \
          "way, restart the app. The build then carries on from where it stopped, or reads interrupted and can be built again. " \
          "25% 7,976 of 31,904 artworks fingerprinted Started")
        expect(text(section("art_index"))).to include("Last heartbeat").and include("(11 minutes ago)")
        expect(section("art_index").at_css("a")).to be_nil
        expect(section("art_index").at_css("button")["disabled"]).to be_present
        expect(page.at_css("main")["data-controller"]).to eq("poll")
        start("art_index")
        expect(flash[:notice]).to eq("An art index build is already queued or running.")
      end

      it "shows that build as interrupted once the queue has failed its job, and lets a build start", :aggregate_failures, :art_matching do
        create(:catalog_refresh_run)
        job = fail_job(claim_job(queue_job(MTG::Art::BuildJob)))
        create(:mtg_art_build, status: "running", finished_at: nil, started_at: 1.hour.ago, heartbeat_at: 11.minutes.ago, job_id: job.active_job_id)

        get admin_catalog_path

        expect(text(section("art_index"))).to start_with("Art index Build art index Interrupted. Build it again to carry on from where it " \
          "stopped. See its failed job")
        expect(section("art_index").at_css("button")["disabled"]).to be_nil
        expect(page.at_css("[data-controller~='poll']")).to be_nil
      end

      # The retried job is the build's own: it waits in the queue, and closes the build when it starts (spec 011 AC-3.2).
      it "shows the crashed build as building again once an admin retries its failed job, which then carries on", :aggregate_failures, :art_matching do
        create(:catalog_refresh_run)
        job = fail_job(claim_job(queue_job(MTG::Art::BuildJob)))
        crashed = create(:mtg_art_build, status: "running", finished_at: nil, started_at: 8.minutes.ago, heartbeat_at: 7.minutes.ago,
          job_id: job.active_job_id)
        post admin_job_retry_path(job.id)

        get admin_catalog_path

        expect(text(section("art_index").at_css(".c-operation__summary"))).to eq("Building.")
        expect(section("art_index").at_css("a")).to be_nil
        expect(section("art_index").at_css("button")["disabled"]).to be_present
        expect(page.at_css("main")["data-controller"]).to eq("poll")
        expect(MTG::ArtBuild.start!(job_id: job.active_job_id, catalog_version: "default-cards-1", settings_digest: "digest")).to be_running
        expect(crashed.reload).to have_attributes(status: "failed", message: "interrupted")
      end

      it "keeps the crashed build interrupted once its failed job is discarded, and lets a build start", :aggregate_failures, :art_matching do
        create(:catalog_refresh_run)
        job = fail_job(claim_job(queue_job(MTG::Art::BuildJob)))
        create(:mtg_art_build, status: "running", finished_at: nil, started_at: 8.minutes.ago, heartbeat_at: 7.minutes.ago, job_id: job.active_job_id)
        post admin_job_discard_path(job.id)

        get admin_catalog_path

        expect(text(section("art_index").at_css(".c-operation__summary"))).to eq("Interrupted. Build it again to carry on from where it stopped.")
        expect(section("art_index").at_css("button")["disabled"]).to be_nil
        expect(page.at_css("[data-controller~='poll']")).to be_nil
        expect { start("art_index") }.to change(SolidQueue::Job, :count).by(1)
      end

      # The build closed its run as failed, and its job waits in the queue to run again (issue #80).
      it "shows a failed build whose job waits to retry as queued to retry, with the reason and the time (AC-4.12)", :aggregate_failures, :art_matching do
        create(:catalog_refresh_run)
        travel_to(Time.utc(2026, 10, 9, 3, 15)) do
          job = queue_job(MTG::Art::BuildJob, wait: 10.minutes)
          create(:mtg_art_build, status: "failed", job_id: job.active_job_id, finished_at: Time.current,
            message: "Catalog::Sources::RateLimitedError: GET https://cards.scryfall.io/small/a.jpg still rate limited after 3 attempts")
          get admin_catalog_path
        end

        expect(text(section("art_index"))).to eq("Art index Build art index Retry now Queued to retry. The last build failed. " \
          "The source was turning requests away for a while (rate limiting). Nothing is wrong on your side. " \
          "Retrying at 9 Oct 2026 03:25 UTC Finished 9 Oct 2026 03:15 UTC Index in use none Technical detail " \
          "Catalog::Sources::RateLimitedError: GET https://cards.scryfall.io/small/a.jpg still rate limited after 3 attempts")
        expect(section("art_index").at_css("a")).to be_nil
        expect(section("art_index").at_css("button")["disabled"]).to be_present
        expect(page.at_css("main")["data-controller"]).to eq("poll")
      end

      it "shows a build queued fresh behind a failed one as plain queued", :aggregate_failures, :art_matching do
        create(:catalog_refresh_run)
        create(:mtg_art_build, status: "failed", job_id: "job-1", message: "boom")
        queue_job(MTG::Art::BuildJob)

        get admin_catalog_path

        expect(text(section("art_index"))).to eq("Art index Build art index Queued.")
      end

      it "shows a finished build's counts (AC-4.7) and a failed one's message and index (AC-4.8)", :aggregate_failures, :art_matching do
        create(:catalog_refresh_run)
        name = art_index_name
        build = create(:mtg_art_build, index_file: name, indexed_count: 31_904, without_image_count: 12, failed_count: 3, finished_at: Time.utc(2026, 10, 9, 5, 0))
        get admin_catalog_path
        expect(text(section("art_index"))).to eq("Art index Build art index Ready. Finished 9 Oct 2026 05:00 UTC " \
          "Artworks indexed 31,904 Without an image 12 Failed images 3")

        build.update!(status: "failed", message: "Errno::ENOSPC: No space left on device")
        get admin_catalog_path
        expect(text(section("art_index"))).to eq("Art index Build art index Failed. An unexpected error stopped it. " \
          "Finished 9 Oct 2026 05:00 UTC Index in use #{name} Technical detail Errno::ENOSPC: No space left on device")
      end

      it "says a finished build's index file is missing, with its facts and an enabled button, and doesn't poll (spec 039 AC-1.8)", :aggregate_failures, :art_matching do
        create(:catalog_refresh_run)
        create(:mtg_art_build, index_file: "art-index-default-cards-1-0123456789abcdef-31904.bin.gz", indexed_count: 31_904,
          without_image_count: 12, failed_count: 3, finished_at: Time.utc(2026, 10, 9, 5, 0))

        get admin_catalog_path

        expect(text(section("art_index"))).to eq("Art index Build art index Index file missing. Build the art index again. " \
          "Finished 9 Oct 2026 05:00 UTC Index file art-index-default-cards-1-0123456789abcdef-31904.bin.gz " \
          "Artworks indexed 31,904 Without an image 12 Failed images 3")
        expect(section("art_index").at_css("button")["disabled"]).to be_nil
        expect(page.at_css("[data-controller~='poll']")).to be_nil
      end

      it "says a finished build is out of date, with its facts and an enabled button, and doesn't poll (spec 053 AC-1.10)", :aggregate_failures, :art_matching do
        create(:catalog_refresh_run)
        name = art_index_name
        create(:mtg_art_build, index_file: name, settings_digest: "0123456789abcdef", indexed_count: 31_904, without_image_count: 12,
          failed_count: 3, finished_at: Time.utc(2026, 10, 9, 5, 0))

        get admin_catalog_path

        expect(text(section("art_index"))).to eq("Art index Build art index Out of date. Built with other settings, so the scanner " \
          "can't use it. Build the art index again. Finished 9 Oct 2026 05:00 UTC Index file #{name} Built with settings " \
          "0123456789abcdef Current settings #{MTG::Art::Settings.digest} Artworks indexed 31,904 Without an image 12 Failed images 3")
        expect(section("art_index").at_css("button")["disabled"]).to be_nil
        expect(section("art_index").at_css("a")).to be_nil
        expect(page.at_css("[data-controller~='poll']")).to be_nil
      end

      it "shows a warning under Ready. for a build made for an older catalog, with an enabled button, and doesn't poll (spec 053 AC-1.10)", :aggregate_failures, :art_matching do
        create(:catalog_refresh_run, source_version: "default-cards-2")
        create(:mtg_art_build, index_file: art_index_name, indexed_count: 31_904, without_image_count: 12, failed_count: 3,
          finished_at: Time.utc(2026, 10, 9, 5, 0))

        get admin_catalog_path

        expect(text(section("art_index"))).to eq("Art index Build art index Ready. Finished 9 Oct 2026 05:00 UTC Artworks indexed 31,904 " \
          "Without an image 12 Failed images 3 Warning Built from catalog default-cards-1; the latest refresh is default-cards-2. " \
          "Cards added since may be missing from it. Build the art index again.")
        expect(section("art_index").at_css("button")["disabled"]).to be_nil
        expect(page.at_css("[data-controller~='poll']")).to be_nil
      end

      it "queues one build when Build art index is pressed with the index out of date (spec 053 AC-3.1)", :aggregate_failures, :art_matching do
        create(:catalog_refresh_run)
        create(:mtg_art_build, index_file: art_index_name, settings_digest: "0123456789abcdef")
        get admin_catalog_path
        expect(section("art_index").at_css("button")["disabled"]).to be_nil

        start("art_index")
        expect(flash[:notice]).to eq("Art index build queued.")
        expect(SolidQueue::Job.where(class_name: "MTG::Art::BuildJob").count).to eq(1)
      end

      it "queues one build when Build art index is pressed with the index file missing (spec 039 AC-3.1)", :aggregate_failures, :art_matching do
        create(:catalog_refresh_run)
        create(:mtg_art_build, index_file: "art-index-default-cards-1-0123456789abcdef-9.bin.gz")
        get admin_catalog_path
        expect(section("art_index").at_css("button")["disabled"]).to be_nil

        start("art_index")
        expect(flash[:notice]).to eq("Art index build queued.")
        expect(SolidQueue::Job.where(class_name: "MTG::Art::BuildJob").count).to eq(1)
      end
    end

    it "runs the same queries however many runs and jobs there are (NFR)", :aggregate_failures do
      create(:catalog_refresh_run)
      queue_job(Catalog::RefreshJob, "mtg", "manual")
      few = count_queries { get admin_catalog_path }
      8.times { |n| create(:catalog_refresh_run, started_at: (n + 2).hours.ago) }
      3.times { queue_job(Catalog::RefreshJob, "mtg", "manual") }
      4.times { fail_job(queue_job(MTG::Art::BuildJob)) }

      expect(count_queries { get admin_catalog_path }).to eq(few)
      expect(response).to have_http_status(:ok)
    end

    it "links to the jobs page" do
      get admin_catalog_path

      expect(page.at_css(".c-pagehead__actions a")["href"]).to eq(admin_jobs_path)
    end
  end

  it "is invisible to a member: 404, and nothing is queued (AC-7.1)", :aggregate_failures do
    sign_in_as(create(:user))

    get admin_catalog_path
    expect(response).to have_http_status(:not_found)
    start("refresh")
    expect(response).to have_http_status(:not_found)
    expect(SolidQueue::Job.count).to eq(0)
  end

  it "sends a visitor who isn't signed in to sign in (AC-7.2)", :aggregate_failures do
    create(:admin)

    get admin_catalog_path
    expect(response).to redirect_to(new_session_path)
    start("refresh")
    expect(response).to redirect_to(new_session_path)
    expect(SolidQueue::Job.count).to eq(0)
  end
end
