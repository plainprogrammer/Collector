# The upgrade proof (spec 031): boots the previous release's image, seeds it through its own code, starts the image built
# from the code under test on the same volume, and fails unless the database upgraded unattended, lost nothing and the app
# serves the collection as it was. The prices database (spec 081 decision 10) is held to the same proof: its file is copied,
# checked and, against a previous release that has one, compared. Orchestration only: the commands are Upgrade::Engine's, the reading of the databases is
# Upgrade::Snapshot and Upgrade::Compare, the rules Upgrade::ExpectedChanges and Upgrade::SeedExceptions.
require "fileutils"
require "json"
require "json_schemer"
require "optparse"
require "timeout"
require "tmpdir"
require_relative "release"
require_relative "snapshot"
require_relative "compare"
require_relative "households"
require_relative "rules"
require_relative "engine"
require_relative "web"

module Upgrade
  class Harness
    Failure = Class.new(StandardError)
    Options = Struct.new(:previous_version, :previous_ref, :timeout, :boot_attempts, :platform, :repository, keyword_init: true)
    Instance = Struct.new(:name, :port, :volume)

    # Releases up to 0.3.0 were published under the old name, at the old package; every later release is published at the new
    # one (spec 092 decision 13, ADR 0033 decision 4). This is the one place in the code that names the old image.
    OLD_REPOSITORY = "ghcr.io/plainprogrammer/collector".freeze
    REPOSITORY = "ghcr.io/plainprogrammer/wyrmshoard".freeze
    LAST_RELEASE_AT_OLD_REPOSITORY = Gem::Version.new("0.3.0")

    # The package that holds a release's image.
    #
    # @param version [String] the release's number, such as "0.3.0"
    # @param override [String, nil] UPGRADE_IMAGE_REPOSITORY, which wins for any version
    # @return [String] the image's repository, without a tag
    def self.repository_for(version, override: nil)
      return override if override

      Gem::Version.new(version) <= LAST_RELEASE_AT_OLD_REPOSITORY ? OLD_REPOSITORY : REPOSITORY
    end

    PULL_ATTEMPTS = 3
    PERMANENT_PULL_FAILURE = /manifest unknown|not found|no matching manifest|unauthorized|denied|requested access|invalid reference|403 Forbidden/i
    # Solid Queue logs "Started <kind>" once each process has trapped signals (#177). One line of each kind is enough while
    # config/queue.yml runs one worker process (JOB_CONCURRENCY unset, as the proof boots it); a second worker would need its own.
    QUEUE_PROCESSES = %w[Dispatcher Worker Scheduler].freeze
    QUEUE_START_ATTEMPTS = 15 # log reads, QUEUE_START_WAIT seconds apart: 28 s of waiting, inside the stop's own 30 s grace
    QUEUE_START_WAIT = 2
    STOP_LOG_LINES = 20
    # The prices database's file in a volume, and the two tables that must be WITHOUT ROWID (spec 081 decisions 3 and 10).
    PRICES_FILE = "production_prices.sqlite3".freeze
    PRICES_WITHOUT_ROWID = %w[current_prices price_changes].freeze
    SEED_LINE = "UPGRADE-SEED-COMPLETE ".freeze
    EMPTY_COLLECTION_MARKER = "c-empty".freeze # the design system's empty-state class, which /collection renders for no lots
    SECRET = "secret-of-the-previous-release-instance-0001".freeze
    RESTORE_SECRET = "a-different-secret-of-the-restored-instance-0002".freeze
    RECURRING = <<~'RUBY'.freeze
      require "yaml"
      expected = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true).fetch("production").keys.sort
      puts SolidQueue::RecurringTask.pluck(:key).sort == expected
    RUBY
    ENQUEUE = <<~'RUBY'.freeze
      job = Catalog::RefreshJob.set(wait: 1.year).perform_later("mtg", "upgrade-enqueued")
      puts SolidQueue::Job.where(active_job_id: job.job_id).exists?
    RUBY

    def self.parse(argv, env: ENV)
      options = Options.new(timeout: 600, boot_attempts: Integer(env.fetch("SMOKE_BOOT_ATTEMPTS", 60)),
        repository: env["UPGRADE_IMAGE_REPOSITORY"])
      rest = OptionParser.new do |parser|
        parser.on("--previous-version VERSION") { options.previous_version = it }
        parser.on("--previous-ref REF") { options.previous_ref = it }
        parser.on("--timeout SECONDS", Integer) { options.timeout = it }
        parser.on("--platform PLATFORM") { options.platform = it }
      end.parse(argv)
      raise ArgumentError, "usage: bin/upgrade-smoke <previous|auto> <current> [--previous-version X.Y.Z | --previous-ref REF] [--timeout SECONDS] [--platform P]" unless rest.size == 2

      [ rest.first, rest.last, options ]
    end

    # Rails prints "== 20261021100001 CreateLocations: migrating" before it runs a migration (AC-3.3).
    def self.failed_migration(log) = log.scan(/^==\s+(\d{14})\s+(\w+):\s+migrating/).last&.join(" ")

    def initialize(previous:, current:, release:, engine:, options:, web: Web.method(:new), out: $stdout, root: Dir.pwd, sleeper: Kernel.method(:sleep))
      @previous_arg = previous
      @current = current
      @release = release
      @engine = engine
      @options = options
      @web = web
      @out = out
      @root = root
      @sleeper = sleeper
      @tag = Process.pid
      @containers = []
      @volumes = []
      @prices = {}
      @step = "start"
    end

    def call
      outer = Signal.trap("TERM") { raise Interrupt } # a runner's timeout-minutes kill is a SIGTERM; `ensure` must still clean up (FR-6)
      @started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      Timeout.timeout(@options.timeout) { prove }
      0
    rescue Failure, Engine::Failure, Snapshot::Missing, Release::Error => error
      report_failure(error.message)
    rescue Timeout::Error
      report_failure("exceeded #{@options.timeout} s (elapsed #{elapsed} s)")
    rescue StandardError => error # an export or seed line that isn't JSON, a copy SQLite can't read: still AC-7.5's report, never a bare backtrace
      report_failure("#{error.class}: #{error.message}")
    ensure
      clean_up
      Signal.trap("TERM", outer) if outer
    end

    private
      def prove
        return unless resolve

        find_seed_and_rules if @plan[:version] || !@plan[:release]
        fetch_previous
        @prices_at_previous = prices_at_previous?
        find_seed_and_rules unless @seed
        @scratch = Dir.mktmpdir("upgrade-smoke")
        old = previous_database
        tables = upgrade(old)
        behaviour_after_upgrade
        backup_leg(old)
        next_release
        @out.puts "OK: #{@plan[:tag]} (#{@digest}) upgraded to #{@release.head[0, 12]}; #{tables} tables compared, behaviour verified, #{elapsed} s"
      end

      # -- steps ---------------------------------------------------------------------------------------------------

      def step(name)
        @step = name
        @out.puts "== #{name}"
      end

      def resolve
        step("resolve")
        @plan =
          if @previous_arg == "auto" then auto_plan
          elsif @options.previous_ref then ref_plan
          else { release: true, tag: nil, version: nil, ref: nil, image: @previous_arg, pull: false }
          end
        @plan&.tap { @out.puts "previous release: #{it[:tag] || "to be read from #{it[:image]}"}" }
      end

      def auto_plan
        version = @release.previous
        if version.nil?
          @out.puts "no previous release; nothing to upgrade from"
          return
        end
        { release: true, tag: version.tag, version: version.number, ref: version.tag, image: "#{Harness.repository_for(version.number, override: @options.repository)}:#{version.number}", pull: true }
      end

      def ref_plan
        ref = @options.previous_ref
        @out.puts "this run is not a release proof: #{@previous_arg} is the build of #{ref}; the seed is next.rb and its exceptions are the `next` ones"
        { release: false, tag: ref, version: nil, ref:, image: @previous_arg, pull: false }
      end

      def find_seed_and_rules
        step("seed and rules")
        name = @plan[:release] ? "#{@plan[:version]}.rb" : "next.rb"
        @seed = File.join(@root, "script/upgrade/seeds", name)
        unless File.file?(@seed)
          raise Failure, "no seed for #{@plan[:tag]}: expected script/upgrade/seeds/#{name}. Cutting a release creates it by renaming seeds/next.rb (docs/releasing.md, \"Cutting a release\")"
        end

        exceptions = SeedExceptions.load(File.join(@root, "script/upgrade/seed_exceptions.yml"), @plan[:release] ? @plan[:version] : "next")
        changes = ExpectedChanges.load(File.join(@root, "script/upgrade/expected_changes.yml"),
          previous_versions: @release.all_migration_versions(@plan[:ref]), current_versions: working_versions + working_prices_versions)
        problems = exceptions.errors + changes.errors
        raise Failure, "script/upgrade yml files: #{problems.join("; ")}" if problems.any?

        @exceptions = exceptions.entries
        @changes = changes
        changes.retired.each { @out.puts "retired: #{[ it.table, it.column ].compact.join(".")} #{it.kind} (migration #{it.migration} is in #{@plan[:tag]})" }
      end

      def fetch_previous
        step("pull")
        image = @plan[:image]
        pull(image) if @plan[:pull] || @engine.image_info(image).nil?
        info = @engine.image_info(image) || raise(Failure, "#{image} is not in the engine after pulling")
        labels = info.dig("Config", "Labels") || {}
        @digest = Array(info["RepoDigests"]).first || info["Id"]
        settle_version(labels) if @plan[:release] && @plan[:version].nil?
        @out.puts "previous: #{@plan[:tag]}  image #{image}  digest #{@digest}  version #{labels["org.opencontainers.image.version"] || "unknown"}  revision #{labels["org.opencontainers.image.revision"] || "unknown"}"
      end

      def pull(image)
        last = nil
        PULL_ATTEMPTS.times do |attempt|
          last = @engine.pull(image, platform: @options.platform)
          return if last.ok?
          break if last.err.match?(PERMANENT_PULL_FAILURE)

          @sleeper.call(5 * (attempt + 1)) if attempt < PULL_ATTEMPTS - 1
        end
        raise Failure, "can't pull #{image} (#{@plan[:tag] || "release unknown"}, #{@options.platform || "this platform"}) from #{image.split("/").first}: #{last.err.strip.lines.last.to_s.strip}"
      end

      def settle_version(labels)
        label = labels["org.opencontainers.image.version"].to_s
        flag = @options.previous_version
        version = flag || (label if label.match?(/\A\d+\.\d+\.\d+\z/))
        raise Failure, "the image's version label is #{label.inspect}, not a stable X.Y.Z; name the release with --previous-version X.Y.Z" unless version

        @out.puts "the image's label says #{label.inspect} and --previous-version says #{flag}; using #{flag}" if flag && label != flag
        @plan.merge!(version:, tag: "v#{version}", ref: "v#{version}")
      end

      def previous_database
        step("boot the previous release")
        @backups = File.join(@scratch, "backups")
        FileUtils.mkdir_p(@backups)
        @engine.own(@current, @backups)
        @volume = new_volume("a")
        instance = boot("previous", @plan[:image], @volume, SECRET, mounts: [ "#{@backups}:/backups" ])
        step("seed")
        @facts = run_seed(instance, @seed, where: @plan[:tag])
        step("before the stop")
        before_stop(instance)
        @backup_expected = backup_task?(instance)
        @backup_file = take_backup(instance) if @backup_expected
        step("stop and snapshot the old database")
        stop_and_snapshot(instance, "old").tap { verify_old(it) }
      end

      def run_seed(instance, path, where:)
        result = @engine.runner(instance.name, File.read(path))
        line = result.out.lines.reverse.find { it.start_with?(SEED_LINE) }
        unless result.ok? && line
          raise Failure, "#{File.basename(path)} failed on #{where} (status #{result.status}):\n#{(result.out + result.err).lines.last(40).join}"
        end

        JSON.parse(line.delete_prefix(SEED_LINE))
      end

      def before_stop(instance)
        @before = pages(@web.call(instance.port))
        raise Failure, "the previous instance shows no sign-up form, so the seed's open sign-up isn't visible: #{@before.inspect}" unless @before[:sign_up].last

        queued = marker_count(instance)
        raise Failure, "the seed's scheduled job (#{@facts["marker"]}) isn't in the queue: found #{queued}" unless queued == 1
      end

      def pages(web)
        signup = web.get("/registration/new")
        { up: web.status("/up"), sign_in: web.status("/session/new"), sign_up: [ signup.status, Web.signup_form?(signup.body) ] }
      end

      # Stops the instance and returns its primary database's snapshot; the prices database's snapshot, when the volume holds
      # one, is kept in @prices under the label.
      def stop_and_snapshot(instance, label)
        wait_for_queue(instance)
        stopping = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        @engine.stop(instance.name)
        took = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - stopping).round(1)
        code = @engine.state(instance.name)[:exit_code]
        unless [ 0, 143 ].include?(code)
          raise Failure, "#{instance.name} stopped with status #{code} after #{took} s, not 0 or 143 (#{code == 137 ? "it was killed at the end of the grace period" : "it did not stop cleanly"}); " \
            "no database was compared. Its last log lines:\n#{@engine.logs(instance.name).lines.last(STOP_LOG_LINES).join}"
        end

        copies = File.join(@scratch, "copies", label)
        FileUtils.mkdir_p(copies)
        @engine.copy_database(volume: instance.volume, image: @current, into: copies)
        @prices[label] =
          if File.file?(File.join(copies, PRICES_FILE))
            Snapshot.open(Snapshot.consolidate(copies, PRICES_FILE, File.join(@scratch, "#{label}_prices.sqlite3")))
          end
        Snapshot.open(Snapshot.consolidate(copies, "production.sqlite3", File.join(@scratch, "#{label}.sqlite3")))
      end

      # A stop that reaches the container before Solid Queue's supervisor and its dispatcher, worker and scheduler have trapped
      # signals is lost (Puma's plugin waits for the supervisor without a bound), so the engine kills the container at the end of
      # the grace period (#177). The proof stops an instance only once all three have logged that they started. An instance whose
      # queue never starts fails the proof (spec 031 FR-5: no warning lets the job pass), naming what is missing and its log.
      def wait_for_queue(instance)
        missing = QUEUE_PROCESSES
        QUEUE_START_ATTEMPTS.times do |attempt|
          log = @engine.logs(instance.name)
          missing = QUEUE_PROCESSES.reject { log.match?(/\bStarted #{it}\b/) }
          return if missing.empty?

          @sleeper.call(QUEUE_START_WAIT) if attempt < QUEUE_START_ATTEMPTS - 1
        end
        raise Failure, "#{instance.name}: Solid Queue's #{missing.join(", ")} didn't log that #{missing.one? ? "it" : "they"} started within #{(QUEUE_START_ATTEMPTS - 1) * QUEUE_START_WAIT} s of /up, " \
          "so the instance was not stopped (a stop before they start is lost, #177). Its last log lines:\n#{@engine.logs(instance.name).lines.last(STOP_LOG_LINES).join}"
      end

      def verify_old(db)
        expected = @release.migration_versions(@plan[:ref]).sort
        actual = db.execute("SELECT version FROM schema_migrations").flatten.sort
        unless expected == actual
          raise Failure, "AC-2.1: schema_migrations of the old database isn't the versions of db/migrate at #{@plan[:tag]} (missing #{expected - actual}, extra #{actual - expected}); #{@plan[:image]} didn't make it"
        end

        verify_old_prices if @prices_at_previous
        label = @plan[:version] || "next"
        report_coverage(SeedExceptions.coverage(db, primary_exceptions, label:, seed: relative(@seed)))
        report_coverage(SeedExceptions.coverage(@prices["old"], prices_exceptions, label:, seed: relative(@seed), only: prices_tables)) if @prices_at_previous

        problems = Compare.seed_problems(db)
        raise Failure, problems.join("\n") if problems.any?
      end

      # A previous release with a prices database made the file with the migrations of its tag's db/prices_migrate (decision 10).
      def verify_old_prices
        raise Failure, "the previous release should have made #{PRICES_FILE}, since #{@plan[:tag]} has db/prices_migrate/; the old volume holds none" unless @prices["old"]

        expected = @release.migration_versions(@plan[:ref], "db/prices_migrate").sort
        actual = @prices["old"].execute("SELECT version FROM schema_migrations").flatten.sort
        return if expected == actual

        raise Failure, "AC-2.1: schema_migrations of the old prices database isn't the versions of db/prices_migrate at #{@plan[:tag]} (missing #{expected - actual}, extra #{actual - expected}); #{@plan[:image]} didn't make it"
      end

      # Prints the notes of a coverage check and fails on its problems.
      def report_coverage(result)
        problems, notes = result
        notes.each { @out.puts it }
        raise Failure, problems.join("\n") if problems.any?
      end

      def upgrade(old)
        step("upgrade")
        instance = boot("upgrade", @current, @volume, SECRET)
        step("snapshot and compare")
        upgraded = stop_and_snapshot(instance, "upgraded")
        @engine.remove(instance.name)
        compare(old, upgraded).tap { check_prices("upgraded", "old") }
      end

      # Prints the comparison; returns how many tables it covered.
      def compare(old, upgraded, optional: [], emptied: [])
        report = Compare.new(old, upgraded, expected: primary_changes, optional:, emptied:).call
        report.to_lines.each { @out.puts it }
        raise Failure, "the upgraded database differs from the old one (see above)" unless report.ok?

        problems = Compare.integrity(upgraded)
        raise Failure, "AC-3.5: #{problems.first(3).join("; ")}" if problems.any?

        problems = Households.problems(upgraded, backfill: !Compare.tables(old).include?("households"))
        raise Failure, "AC-6.1: #{problems.first(3).join("; ")}" if problems.any?

        @out.puts "households: ok#{" (backfilled)" unless Compare.tables(old).include?("households")}"

        missing = (working_versions + @release.migration_versions(@plan[:ref])) - upgraded.execute("SELECT version FROM schema_migrations").flatten
        raise Failure, "AC-3.2: schema_migrations of the upgraded database lacks #{missing}" if missing.any?

        report.lines.size
      end

      # The prices database of a volume (AC-6.4, AC-6.5): it exists, records the migrations of the code under test and of the old
      # one, passes SQLite's checks and has its two WITHOUT ROWID tables; and, when the previous release had one, nothing in it
      # was lost or changed beyond the expected changes of its tables.
      def check_prices(label, old_label)
        prices = @prices[label] || raise(Failure, "the #{label} volume holds no #{PRICES_FILE}; the code under test creates it on its first start")
        old = @prices[old_label]
        recorded = prices.execute("SELECT version FROM schema_migrations").flatten
        missing = (working_prices_versions + (old ? old.execute("SELECT version FROM schema_migrations").flatten : [])) - recorded
        raise Failure, "AC-3.2: schema_migrations of the #{label} prices database lacks #{missing}" if missing.any?

        problems = Compare.integrity(prices)
        raise Failure, "AC-3.5: the #{label} prices database: #{problems.first(3).join("; ")}" if problems.any?

        check_without_rowid(prices, label)
        @out.puts "prices: #{Compare.tables(prices).size} tables, schema #{recorded.max}, WITHOUT ROWID on #{PRICES_WITHOUT_ROWID.join(" and ")}"
        compare_prices(old, prices, label) if old
      end

      def check_without_rowid(prices, label)
        PRICES_WITHOUT_ROWID.each do |table|
          sql = prices.get_first_value("SELECT sql FROM sqlite_master WHERE type = 'table' AND name = ?", [ table ]).to_s
          raise Failure, "the #{label} prices database's #{table} is not WITHOUT ROWID (spec 081 decision 3)" unless sql.match?(/WITHOUT ROWID\s*(?:\/\*.*\*\/)?\s*\z/m)
        end
      end

      def compare_prices(old, prices, label)
        report = Compare.new(old, prices, expected: prices_changes).call
        report.to_lines.each { @out.puts it }
        raise Failure, "the prices database of the #{label} volume differs from the old one (see above)" unless report.ok?
      end

      def behaviour_after_upgrade
        step("behaviour")
        check_behaviour(boot("behaviour", @current, @volume, SECRET), queue: true)
      end

      def check_behaviour(instance, queue:)
        webs = @facts["users"].to_h do |user|
          web = @web.call(instance.port)
          raise Failure, "AC-5.1: #{who(user)} couldn't sign in with their old password" unless web.sign_in(user["email"], @facts["password"])

          [ user["email"], web ]
        end
        owner = @facts["users"].find { it["lots"].positive? }
        empty = @facts["users"].find { it["lots"].zero? }
        check_collections(webs, owner, empty)
        after = pages(@web.call(instance.port))
        raise Failure, "AC-5.3: #{@before.inspect} before the stop, #{after.inspect} after" unless after == @before

        check_locations(webs.fetch(owner["email"]))
        check_export(webs.fetch(owner["email"]), owner)
        check_recurring(instance)
        check_queue(instance) if queue
      end

      def check_collections(webs, owner, empty)
        listed = webs.fetch(owner["email"]).get("/collection").body
        missing = owner["names"].reject { listed.include?(it) }
        raise Failure, "AC-5.2: #{who(owner)}'s collection page doesn't list #{missing.size} of the #{owner["names"].size} seeded names (first: position #{owner["names"].index(missing.first) + 1})" if missing.any?

        other = webs.fetch(empty["email"]).get("/collection")
        leaked = owner["names"].select { other.body.include?(it) }
        raise Failure, "AC-5.2: #{who(empty)}'s collection page answered #{other.status} and shows #{leaked.size} of another collector's seeded names" if other.status != 200 || leaked.any?
        raise Failure, "AC-5.2: #{who(empty)}'s collection page answered #{other.status} but isn't the empty collection (no #{EMPTY_COLLECTION_MARKER} element)" unless other.body.include?(EMPTY_COLLECTION_MARKER)
      end

      def check_locations(web)
        return if @facts["locations"].empty?

        body = web.get("/locations").body
        missing = @facts["locations"].reject { body.include?(it) }
        raise Failure, "AC-5.4: the locations page doesn't list #{missing.size} of the #{@facts["locations"].size} seeded locations" if missing.any?
      end

      # Failures name a collector by position and give counts, never an email, card or location name (spec 031 NFR Security).
      def who(user) = "collector #{@facts["users"].index(user) + 1} of #{@facts["users"].size}"

      def check_export(web, owner)
        response = web.get("/collection/export")
        raise Failure, "AC-5.5: /collection/export answered #{response.status}" unless response.status == 200

        document = JSON.parse(response.body)
        schema = File.join(@root, "app/models/export_format/v#{document["format_version"]}.schema.json")
        raise Failure, "AC-5.5: the export names format_version #{document["format_version"].inspect}, which this checkout has no schema for" unless File.file?(schema)

        errors = JSONSchemer.schema(JSON.parse(File.read(schema))).validate(document).first(3).map { it["error"] }
        raise Failure, "AC-5.5: the export doesn't validate against #{File.basename(schema)}: #{errors.join("; ")}" if errors.any?
        raise Failure, "AC-5.5: the export holds #{document["lots"].size} lots, the seed made #{owner["lots"]}" unless document["lots"].size == owner["lots"]
      end

      def check_recurring(instance)
        state = nil
        30.times do
          state = @engine.runner(instance.name, RECURRING).out.lines.last.to_s.strip
          break if state == "true"

          @sleeper.call(2)
        end
        raise Failure, "AC-5.6: the production recurring tasks of config/recurring.yml aren't all registered (got #{state.inspect})" unless state == "true"
      end

      def check_queue(instance)
        count = marker_count(instance)
        raise Failure, "AC-5.7: the scheduled job #{@facts["marker"]} is no longer in the queue (found #{count})" unless count == 1

        queued = @engine.runner(instance.name, ENQUEUE).out.lines.last.to_s.strip
        raise Failure, "AC-5.7: a job enqueued on the upgraded instance has no row in solid_queue_jobs (got #{queued.inspect})" unless queued == "true"
      end

      def marker_count(instance)
        @engine.runner(instance.name, %(puts SolidQueue::Job.where("arguments LIKE ?", "%#{@facts["marker"]}%").count)).out.lines.last.to_s.strip.to_i
      end

      def backup_task?(instance) = @engine.tasks(instance.name).out.include?("backup:create")

      # Takes the backup while the previous instance runs, into the directory mounted at /backups (decision 7).
      def take_backup(instance)
        result = @engine.task(instance.name, "backup:create[/backups]")
        # Either prefix, because a previous build given by ref has no version (spec 092 decision 13).
        unless result.ok? && result.out.match?(%r{Backup written: /backups/(?:wyrms-hoard-backup|collector-backup)-})
          raise Failure, "backup:create failed on #{@plan[:tag]}:\n#{(result.out + result.err).strip}"
        end

        files = @engine.list_directory(@current, @backups)
        raise Failure, "the backup directory should hold exactly one file; it holds: #{files.inspect}" unless files.size == 1

        files.first
      end

      # Skipped only when the previous release lists no backup task (AC-6.4). Otherwise the backup it took is restored by the
      # code under test onto a fresh volume under another secret, and the databases are judged as the upgrade's are, except that
      # the sessions the restore ends are expected gone (P4) and AC-5.7 doesn't apply (the backup doesn't hold the queue). A
      # backup of a release before spec 081 holds the primary only, so the restored instance's prices file is the one its first
      # start creates; a later release's backup holds the prices database too, and it is compared with the old one.
      def backup_leg(old)
        step("backup leg")
        return @out.puts("previous release #{@plan[:tag]} has no backup task; backup leg skipped") unless @backup_expected

        volume = new_volume("restored")
        result = @engine.restore(image: @current, volume:, directory: @backups, file: @backup_file)
        raise Failure, "AC-6.3: backup:restore refused the backup #{@plan[:tag]} took: #{(result.out + result.err).strip.lines.last}" unless result.ok?

        instance = boot("restored", @current, volume, RESTORE_SECRET)
        restored = stop_and_snapshot(instance, "restored")
        @engine.remove(instance.name)
        compare(old, restored, optional: ExpectedChanges.restore_effects, emptied: ExpectedChanges::RESTORE_ENDS_SESSIONS)
        check_prices("restored", "old")
        check_behaviour(boot("restored-behaviour", @current, volume, RESTORE_SECRET), queue: false)
      end

      def next_release
        step("seed of the next release")
        seed = File.join(@root, "script/upgrade/seeds/next.rb")
        raise Failure, "script/upgrade/seeds/next.rb is missing; releasing renames it, so a new one must be added (docs/releasing.md)" unless File.file?(seed)

        instance = boot("next", @current, new_volume("next"), SECRET)
        run_seed(instance, seed, where: "the code under test")
        database = stop_and_snapshot(instance, "next")
        exceptions = SeedExceptions.load(File.join(@root, "script/upgrade/seed_exceptions.yml"), "next")
        raise Failure, exceptions.errors.join("; ") if exceptions.errors.any?

        report_coverage(SeedExceptions.coverage(database, split_exceptions(exceptions.entries).last, label: "next", seed: "script/upgrade/seeds/next.rb"))
        prices = @prices["next"] || raise(Failure, "the next volume holds no #{PRICES_FILE}, so the seed of the next release filled no prices table")
        report_coverage(SeedExceptions.coverage(prices, split_exceptions(exceptions.entries).first, label: "next", seed: "script/upgrade/seeds/next.rb", only: prices_tables))

        problems = Compare.seed_problems(database)
        raise Failure, problems.join("\n") if problems.any?

        households = Households.problems(database)
        raise Failure, "AC-6.1: the next snapshot: #{households.first(3).join("; ")}" if households.any?
      end

      # -- containers ----------------------------------------------------------------------------------------------

      def new_volume(label)
        name = "upgrade-smoke-#{@tag}-#{label}"
        @volumes << name
        @engine.create_volume(name)
        name
      end

      def boot(label, image, volume, secret, mounts: [])
        name = "upgrade-smoke-#{@tag}-#{label}"
        @containers << name
        @engine.start(name:, volume:, secret:, image:, mounts:)
        Instance.new(name, @engine.port(name), volume).tap { wait_for_up(it, label) }
      end

      def wait_for_up(instance, label)
        web = @web.call(instance.port)
        @options.boot_attempts.times do
          return if web.status("/up") == 200
          raise Failure, boot_failure(instance, label) unless @engine.state(instance.name)[:running]

          @sleeper.call(2)
        end
        raise Failure, "#{label}: /up did not answer 200 within #{@options.boot_attempts * 2} s\n#{@engine.logs(instance.name).lines.last(60).join}"
      end

      def boot_failure(instance, label)
        logs = @engine.logs(instance.name)
        migration = self.class.failed_migration(logs)
        about = migration ? " The last migration it began was #{migration}, upgrading the database of #{@plan[:tag]}." : ""
        "#{label}: the container exited before /up answered.#{about}\n#{logs.lines.last(60).join}"
      end

      def clean_up
        @containers.each { |name| quietly { @engine.remove(name) } }
        @volumes.each { |name| quietly { @engine.remove_volume(name) } }
        return unless @scratch

        quietly { @engine.remove_directory(@current, @scratch) }
        FileUtils.rm_rf(@scratch)
      end

      def quietly
        yield
      rescue StandardError
        nil
      end

      # -- reporting -----------------------------------------------------------------------------------------------

      def report_failure(message)
        @out.puts "FAIL: #{@step}: #{message}"
        @out.puts "  previous: #{@plan&.dig(:tag) || "not resolved"} #{@digest}"
        @out.puts "  commit: #{@release.head}"
        @out.puts "  read: the lines above; the container's log is printed where a boot failed"
        @out.puts "  reproduce: #{reproduce}"
        1
      end

      def reproduce
        flags = []
        flags += [ "--previous-ref", @plan[:ref] ] if @plan && !@plan[:release]
        flags += [ "--platform", @options.platform ] if @options.platform
        "bin/upgrade-smoke #{[ @plan&.dig(:image) || @previous_arg, @current, *flags ].join(" ")}"
      end

      def elapsed = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - @started).round

      # The primary's only, because compare checks its schema_migrations against this list; a prices version there would fail every upgrade.
      def working_versions = Dir[File.join(@root, "db/migrate/*.rb")].filter_map { File.basename(it)[/\A\d+/] }

      def working_prices_versions = Dir[File.join(@root, "db/prices_migrate/*.rb")].filter_map { File.basename(it)[/\A\d+/] }

      # The tables of the prices database, read from its structure file (spec 081 decision 10); not schema_migrations or ar_internal_metadata.
      def prices_tables
        @prices_tables ||= File.read(File.join(@root, "db/prices_structure.sql")).scan(/^CREATE TABLE (?:IF NOT EXISTS )?"([^"]+)"/).flatten - Compare::SKIPPED
      end

      def prices_entry?(entry) = prices_tables.include?(entry.table)

      # Expected changes and seed exceptions are split by the prices tables, so each comparison gets the entries of its own
      # database and an entry for no table at all stays in the primary's list, where it is flagged as unmatched.
      def primary_changes = @changes.live.reject { prices_entry?(it) }

      def prices_changes = @changes.live.select { prices_entry?(it) }

      def primary_exceptions = split_exceptions(@exceptions).last

      def prices_exceptions = split_exceptions(@exceptions).first

      def split_exceptions(entries) = entries.partition { prices_tables.include?(it.table) }

      # Whether the previous release has a prices database: its tag has db/prices_migrate/. Read after fetch_previous, because
      # settle_version sets the ref of an image named without a version only during the fetch; with no ref it is false.
      def prices_at_previous? = !@plan[:ref].nil? && @release.migration_versions(@plan[:ref], "db/prices_migrate").any?

      def relative(path) = path.delete_prefix("#{@root}/")
  end
end
