require Rails.root.join("lib/wyrms_hoard/backup").to_s
require "open3"
require "rbconfig"
require "tmpdir"

# Support for spec 030's examples (decision 9 layer 1, AC-5.4). Tag a group :backup for the helpers and a scratch
# directory removed after each example; add :committed when the example commits rows (VACUUM INTO can't run inside a
# transaction and the writers of AC-1.2 and AC-1.3 use their own connections), which empties the test database
# before and after it.
module BackupHelpers
  PRODUCTION_NAMES = { "primary" => "production.sqlite3", "cache" => "production_cache.sqlite3",
    "queue" => "production_queue.sqlite3", "cable" => "production_cable.sqlite3", "prices" => "production_prices.sqlite3" }.freeze
  SECRETS = { "SECRET_KEY_BASE" => "sk-recognisable-secret-key-base-value-30303",
    "RAILS_MASTER_KEY" => "mk-recognisable-master-key-value-40404",
    "WYRMS_HOARD_TRUSTED_PROXIES" => "198.51.100.77" }.freeze
  # The app's writers for AC-1.2, AC-1.3 and AC-4.8, as a script for a child process with a connection of its own, so that nothing of
  # the backup's process (its Ruby threads, its Active Record pool) can stand in for contention. Each commit is logged as
  # "kind started finished account_id" in wall-clock seconds, and a file's appearance stops it.
  WRITER = <<~'RUBY'.freeze
    require "bundler/setup"
    require "sqlite3"
    database_path, log_path, stop_path, kind, account_id, *entry_ids = ARGV
    database = SQLite3::Database.new(database_path)
    database.busy_timeout = 5_000
    database.execute("PRAGMA foreign_keys = ON")
    log = File.open(log_path, "a")
    log.sync = true
    now = -> { Process.clock_gettime(Process::CLOCK_REALTIME) }
    index = 0
    until File.exist?(stop_path)
      started = now.call
      stamp = "2026-10-21 14:21:00"
      created = nil
      begin
        database.transaction(:immediate) do
          if kind == "prices"
            created = index
            database.execute("INSERT INTO price_changes (catalog_entry_id, price_source_id, price_series_id, recorded_on, cents) VALUES (?, 1, 1, '2026-10-21', 1)", [ index ])
          elsif kind == "pairs"
            database.execute("INSERT INTO households (name, created_at, updated_at) VALUES ('Pair #{index}', ?, ?)", [ stamp, stamp ])
            database.execute("INSERT INTO accounts (created_at, updated_at, household_id) VALUES (?, ?, ?)", [ stamp, stamp, database.last_insert_row_id ])
            created = database.last_insert_row_id
            database.execute("INSERT INTO users (account_id, name, email_address, password_digest, created_at, updated_at) VALUES (?, ?, ?, 'x', ?, ?)",
              [ created, "Pair #{index}", "pair#{index}@example.test", stamp, stamp ])
          else
            created = account_id
            database.execute("INSERT INTO lots (account_id, catalog_entry_id, quantity, lot_key, created_at, updated_at) VALUES (?, ?, 1, ?, ?, ?)",
              [ account_id, entry_ids[index % entry_ids.size], "writer-#{index}", stamp, stamp ])
          end
        end
        log.puts "#{kind} #{started} #{now.call} #{created}"
      rescue SQLite3::Exception => error
        log.puts "error #{error.class}"
      end
      index += 1
    end
  RUBY
  Seed = Data.define(:user, :entries, :lots, :values)

  # The example's scratch directory, made on first use; {#remove_scratch!} deletes it.
  #
  # @return [Pathname]
  def scratch_root = (@scratch_root ||= Pathname(Dir.mktmpdir("wyrms-hoard-backup-spec")))

  # A directory under the example's scratch root, created. Several names make several directories.
  def scratch(name) = scratch_root.join(name).tap(&:mkpath)

  # A path under the scratch root that isn't created.
  def scratch_path(name) = scratch_root.join(name)

  def remove_scratch!
    return unless @scratch_root

    @scratch_root.glob("**/*").select(&:directory?).each { it.chmod(0o755) }
    FileUtils.remove_entry(@scratch_root, true)
    @scratch_root = nil
  end

  # Each production database's file in +directory+, as a volume holds them.
  def production_paths(directory) = PRODUCTION_NAMES.transform_values { directory.join(it) }
  # The databases of a volume at +directory+, all five, as a restore onto it sees them.
  def databases_for(directory) = WyrmsHoard::Backup::Databases.new(production_paths(directory))
  # The test environment's primary database file.
  def instance_database = WyrmsHoard::Backup::Databases.configured.primary
  # The test environment's prices database file, beside instance_database (spec 081 decision 12).
  def instance_prices_database = WyrmsHoard::Backup::Databases.configured.prices
  # The primary's schema versions as this release's migrations name them, what a restore compares a backup's with.
  #
  # @return [Array<String>]
  def release_versions = WyrmsHoard::Backup.release_schema_versions

  # The examples' clock: the second a backup is taken (decision 5's file name).
  def clock_at(time = Time.utc(2026, 10, 21, 14, 21, 0)) = Struct.new(:now).new(time)

  # Recognisable values, so that AC-1.7 and AC-1.8 can search for them.
  def seed_instance(lots: 3)
    user = create(:user, name: "Zebra Quartz", email_address: "zebra.quartz@example.test")
    entries = Array.new(lots) { |index| create(:mtg_printing, entry: create(:catalog_entry, name: "Zebra Quartz Dragon #{index}")).entry }
    made = entries.map { |entry| create(:lot, account: user.account, entry:, quantity: 2) }
    Seed.new(user:, entries:, lots: made, values: [ "Zebra Quartz", "zebra.quartz@example.test", "Zebra Quartz Dragon" ])
  end

  # One price source, one series and +current+ current prices (one per entry id), through PricesRecord, so that a prices
  # snapshot has rows to carry (spec 081 AC-4.1). The source and the series are id 1.
  def seed_prices(entry_ids:, current: entry_ids.size)
    connection = PricesRecord.lease_connection
    stamp = "2026-10-21 14:21:00"
    connection.execute("INSERT INTO price_sources (id, key, name, attribution, created_at, updated_at) VALUES (1, 'source', 'Source', 'Attribution', '#{stamp}', '#{stamp}')")
    connection.execute("INSERT INTO price_series (id, finish, currency, kind, created_at, updated_at) VALUES (1, 'nonfoil', 'USD', 'market', '#{stamp}', '#{stamp}')")
    entry_ids.first(current).each do |id|
      connection.execute("INSERT INTO current_prices (catalog_entry_id, price_source_id, price_series_id, cents, reported_on, changed_on) VALUES (#{id.to_i}, 1, 1, 100, '2026-10-21', '2026-10-21')")
    end
  end

  # A session with a pending bulk selection (a mark) and a bulk removal, the working state a restore clears (decision 3).
  def seed_session(user, lot)
    session = user.sessions.create!
    BulkSelection.for(session).marks.create!(account: user.account, lot:)
    BulkRemoval.create!(session:, account: user.account, copies: 1)
    session
  end

  # +prices_source+ is read at the call: a spec that stubs Databases.configured passes it, taken before the stub.
  def create_backup(into: scratch("backups"), source: instance_database, prices_source: instance_prices_database, clock: clock_at, **options)
    WyrmsHoard::Backup::Create.new(directory: into, source:, prices_source:, clock:, **options).call.path
  end

  # Restores +file+ onto +volume+ through WyrmsHoard::Backup::Restore as the rake task does, with this release's versions.
  #
  # @param file [Pathname, String] a backup file
  # @param volume [Pathname] the directory to restore onto, a fresh scratch directory by default
  # @param options [Hash] further Restore options, such as +free_space:+ or +checkpoint:+
  # @return [WyrmsHoard::Backup::Restore::Result]
  # @raise [WyrmsHoard::Backup::Refusal] when the restore refuses
  def restore_backup(file, volume: scratch("volume"), **options)
    WyrmsHoard::Backup::Restore.new(file:, databases: databases_for(volume), release_versions:, **options).call
  end

  # The manifest of a snapshot file built by hand (a damaged or altered one), not made by backup:create. Version 2, with a
  # prices member, when +prices_snapshot+ (a path) is given; a +prices:+ among +changes+ overrides that member.
  def manifest_for(snapshot_path, prices_snapshot: nil, **changes)
    snapshot = WyrmsHoard::Backup::Snapshot.new(snapshot_path)
    fields = { backup_format_version: 1, taken_at: "2026-10-21T14:21:00Z", schema_version: release_versions.max_by(&:to_i),
      snapshot_bytes: snapshot_path.size, snapshot_sha256: Digest::SHA256.file(snapshot_path).hexdigest,
      counts: { "accounts" => 0, "users" => 0, "lots" => 0 } }
    fields[:counts] = snapshot.counts unless changes.key?(:counts)
    fields.merge!(backup_format_version: 2, prices: changes.fetch(:prices) { prices_member_for(prices_snapshot) }) if prices_snapshot
    WyrmsHoard::Backup::Manifest.new(**fields.merge(changes))
  end

  # The prices member of a manifest for a prices snapshot file built by hand.
  def prices_member_for(path)
    prices = WyrmsHoard::Backup::Snapshot.new(path)
    { "schema_version" => prices.schema_versions.max_by(&:to_i), "snapshot_bytes" => path.size,
      "snapshot_sha256" => Digest::SHA256.file(path).hexdigest, "counts" => prices.counts(WyrmsHoard::Backup::Manifest::PRICES_COUNT_NAMES) }
  end

  # An archive built by hand around a snapshot file, with a correct manifest unless changes say otherwise. Version 2 when
  # +prices_snapshot+ (a path) is given.
  def archive_of(snapshot_path, into: scratch("archives"), name: "wyrms-hoard-backup-20261021T142100Z.tar.gz", prices_snapshot: nil, **changes)
    into.join(name).tap do
      WyrmsHoard::Backup::Archive.write(it, manifest: manifest_for(snapshot_path, prices_snapshot:, **changes), snapshot: snapshot_path, prices: prices_snapshot)
    end
  end

  # A .tar.gz built by hand from [name, bytes] pairs, for the files AC-3.3 and AC-3.4 refuse.
  def raw_archive(*entries, into: scratch("archives"), name: "wyrms-hoard-backup-20261021T142100Z.tar.gz")
    into.join(name).tap do |path|
      File.open(path, "wb") do |file|
        gzip = Zlib::GzipWriter.new(file)
        tar = Gem::Package::TarWriter.new(gzip)
        entries.each { |entry_name, bytes| tar.add_file_simple(entry_name, 0o600, bytes.bytesize) { it.write(bytes) } }
        tar.close
        gzip.finish
      end
    end
  end

  # A copy of the test database (schema, and the rows committed so far), made with VACUUM INTO as a backup does.
  def copy_of_instance(name = "copy.sqlite3")
    scratch_path(name).tap { |path| WyrmsHoard::Backup::Snapshot.take(source: instance_database, into: path) }
  end

  def sqlite(path, readonly: false)
    SQLite3::Database.new(path.to_s, readonly:).tap { it.busy_timeout = 5_000 }.then do |db|
      yield db
    ensure
      db.close
    end
  end

  # Overwrites the root page of a table, so that the b-tree can't be read (AC-1.5, AC-3.7).
  def damage_table!(path, table)
    root, size = sqlite(path) { |db| [ db.get_first_value("SELECT rootpage FROM sqlite_master WHERE name = ?", [ table ]), db.get_first_value("PRAGMA page_size") ] }
    File.open(path, "r+b") { |file| file.seek((root - 1) * size) && file.write("\xFF".b * size) }
  end

  # Runs +code+ in a plain Ruby child that has loaded the backup library and is stopped (SIGKILL) when the command
  # reaches +step+ (its checkpoint). A real kill, not a rescued exception: no ensure block runs (AC-1.6, AC-2.6).
  def run_killed_at(step, code, *arguments)
    prelude = <<~RUBY
      require "bundler/setup"
      require "json"
      require "wyrms_hoard/backup"
      STEP = ARGV.shift.to_sym
      STOP_HERE = ->(reached) { Process.kill("KILL", Process.pid) if reached == STEP }
    RUBY
    pid = Process.spawn(RbConfig.ruby, "-I", Rails.root.join("lib").to_s, "-e", prelude + code, step.to_s, *arguments.map(&:to_s),
      chdir: Rails.root.to_s, out: File::NULL, err: File::NULL)
    status = Process.wait2(pid).last
    expect(status.signaled? && status.termsig == 9).to be(true), "the run wasn't stopped at #{step}: #{status.inspect}"
  end

  # A child Rails process on a database file and its prices file beside it (spec 081 decision 12): an instance as a booted
  # one would be. DATABASE_URL reaches the primary only, so the prices database gets PRICES_DATABASE_URL: without it the
  # child would open the suite's own test prices file. Each command gets its own SCHEMA path, absent when it starts: Rails
  # returns SCHEMA as every database's schema file, so both databases are built by their migrations, any dump lands in the
  # scratch directory, and neither db/schema.rb nor db/prices_structure.sql is written (AC-6.9).
  def app_command(database, *command, prices: prices_beside(database), environment: {})
    env = { "RAILS_ENV" => "test", "DATABASE_URL" => "sqlite3:#{database}", "PRICES_DATABASE_URL" => "sqlite3:#{prices}",
      "SCHEMA" => scratch_path("schema-#{SecureRandom.hex(4)}.dump").to_s }.merge(environment)
    Open3.capture3(env, Rails.root.join("bin/rails").to_s, *command, chdir: Rails.root.to_s)
  end

  # The prices file a volume holds beside +database+: production_prices.sqlite3 beside production.sqlite3, or
  # <name>_prices.sqlite3 beside any other name.
  def prices_beside(database)
    path = Pathname(database)
    path.dirname.join(path.basename.to_s == "production.sqlite3" ? "production_prices.sqlite3" : "#{path.basename(".sqlite3")}_prices.sqlite3")
  end

  # Empties every table the application knows in both databases (not the FTS5 index's shadow tables, which a DELETE would
  # corrupt; no spec of this feature creates catalog names), leaving the schema and its versions.
  def clear_instance!
    keep = %w[schema_migrations ar_internal_metadata]
    [ ActiveRecord::Base, PricesRecord ].each do |klass|
      connection = klass.lease_connection
      connection.disable_referential_integrity do
        (connection.tables - keep).grep_v(/\Acatalog_names_fts/).each { |table| connection.execute("DELETE FROM #{connection.quote_table_name(table)}") }
      end
    end
  end

  # The Refusal a block raises, or nil when it doesn't raise one.
  def refusal_of
    yield
    nil
  rescue WyrmsHoard::Backup::Refusal => refusal
    refusal
  end

  def with_env(values)
    saved = values.keys.to_h { [ it, ENV[it] ] }
    values.each { |name, value| ENV[name] = value }
    yield
  ensure
    saved.each { |name, value| ENV[name] = value }
  end

  # Every file of a directory by name and SHA-256: "every file is as it was" (AC-2.5, AC-3.x).
  def checksums(directory)
    directory.children.select(&:file?).to_h { [ it.basename.to_s, Digest::SHA256.file(it).hexdigest ] }
  end

  # Every table's rows as sorted strings, for comparing two databases table by table (AC-2.1, AC-2.7).
  def table_rows(path)
    sqlite(path, readonly: true) do |database|
      database.execute("SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' ORDER BY name").flatten
        .to_h { |table| [ table, database.execute("SELECT * FROM #{table}").map(&:inspect).sort ] }
    end
  end

  # The +entry+ (primary.sqlite3 or prices.sqlite3) inside an archive, written out to a scratch file.
  def unpack_snapshot(archive, name = "unpacked.sqlite3", entry: "primary.sqlite3")
    scratch_path(name).tap do |path|
      File.open(path, "wb") { |file| WyrmsHoard::Backup::Archive.read(archive) { |chunk, entry_name| file.write(chunk) if entry_name == entry } }
    end
  end

  def captured_streams
    out, err = StringIO.new, StringIO.new
    original = [ $stdout, $stderr ]
    $stdout, $stderr = out, err
    status = 0
    begin
      yield
    rescue SystemExit => stopped
      status = stopped.status
    end
    [ out.string, err.string, status ]
  ensure
    $stdout, $stderr = original
  end

  # Points Active Record and PricesRecord at a restored primary and prices file for the block, as an instance started on that
  # volume would be, then back at the test databases. Requests made in the block meet those files' rows only (AC-2.2, AC-2.4,
  # AC-2.8 to AC-2.10). Each new config keeps its name, because HealthController#check_database finds pools by name.
  def with_restored_instance(path, prices: prices_beside(path))
    pairs = [ [ ActiveRecord::Base, path ], [ PricesRecord, prices ] ].map { |klass, file| [ klass, klass.connection_db_config, file ] }
    pairs.each do |klass, config, file|
      klass.connection_pool.disconnect!
      klass.establish_connection(ActiveRecord::DatabaseConfigurations::HashConfig.new(config.env_name, config.name, config.configuration_hash.merge(database: file.to_s)))
    end
    yield
  ensure
    pairs&.each do |klass, config, _file|
      klass.connection_pool.disconnect!
      klass.establish_connection(config)
    end
  end

  # What Rails logged while the block ran (the commands log nothing, AC-1.7).
  def captured_log
    io = StringIO.new
    logger = ActiveSupport::Logger.new(io)
    Rails.logger.broadcast_to(logger)
    yield
    io.string
  ensure
    Rails.logger.stop_broadcasting_to(logger)
  end
end

RSpec.shared_context "with a committed instance" do
  self.use_transactional_tests = false

  before { clear_instance! }
  after { clear_instance! }
end

RSpec.configure do |config|
  config.include BackupHelpers, :backup
  config.include_context "with a committed instance", :committed
  config.after(:each, :backup) { remove_scratch! }
end
