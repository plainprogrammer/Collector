require "rails_helper"
require "tmpdir"
require "fileutils"
require "sqlite3"
require Rails.root.join("lib/wyrms_hoard/ci_worker_databases").to_s

# Spec 093 decision 4's database copies.
RSpec.describe WyrmsHoard::CiWorkerDatabases, type: :model do
  def seed_worker_one(root)
    FileUtils.mkdir_p(File.join(root, "storage"))
    %w[test test_prices].each do |name|
      db = SQLite3::Database.new(File.join(root, "storage", "#{name}.sqlite3"))
      db.execute("CREATE TABLE t (v TEXT)")
      db.execute("INSERT INTO t VALUES (?)", [ name ])
      db.close
    end
  end

  def storage(root, name) = File.join(root, "storage", name)

  describe ".copy" do
    it "copies nothing for one worker (AC-1.11)" do
      Dir.mktmpdir("ci_worker_databases") do |root|
        expect(described_class.copy(workers: 1, root:)).to eq([])
      end
    end

    it "copies to each worker", :aggregate_failures do
      Dir.mktmpdir("ci_worker_databases") do |root|
        seed_worker_one(root)
        written = described_class.copy(workers: 3, root:)

        expect(written.size).to eq(4)
        [ 2, 3 ].each do |k|
          expect(File.binread(storage(root, "test#{k}.sqlite3"))).to eq(File.binread(storage(root, "test.sqlite3")))
          expect(File.binread(storage(root, "test#{k}_prices.sqlite3"))).to eq(File.binread(storage(root, "test_prices.sqlite3")))
        end
      end
    end

    it "removes the stale WAL and SHM files of a worker", :aggregate_failures do
      Dir.mktmpdir("ci_worker_databases") do |root|
        seed_worker_one(root)
        %w[test2 test2_prices].each do |name|
          File.write(storage(root, "#{name}.sqlite3-wal"), "stale")
          File.write(storage(root, "#{name}.sqlite3-shm"), "stale")
        end
        described_class.copy(workers: 2, root:)

        expect(Dir.glob(storage(root, "*-{wal,shm}"))).to be_empty
        db = SQLite3::Database.new(storage(root, "test2.sqlite3"))
        expect(db.execute("PRAGMA integrity_check")).to eq([ [ "ok" ] ])
        db.close
      end
    end
  end
end
