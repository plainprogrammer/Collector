require Rails.root.join("lib/wyrms_hoard/backup").to_s

# The operator's backup and restore (spec 030, ADR 0024, docs/backup-restore.md). Neither task depends on :environment, so
# neither initializes the application: no initializers, no queue or cache connection, no secret_key_base, and no Active
# Record connection that could create the primary's file (research.md 1 and 2). The logic is in lib/wyrms_hoard/backup/.
namespace :backup do
  desc %(Back up the primary and prices databases into DIRECTORY, an existing directory the container's user can write: bin/rails "backup:create[/backups]")
  task :create, [ :directory ] do |_task, args|
    WyrmsHoard::Backup.run do
      directory = WyrmsHoard::Backup.argument(args, :directory, 'bin/rails "backup:create[/path/to/directory]"')
      puts WyrmsHoard::Backup::Create.new(directory:).call.report
    end
  end

  desc %(Restore a backup onto a fresh volume, before Wyrm's Hoard's first start: bin/rails "backup:restore[/backups/wyrms-hoard-backup-20261021T142100Z.tar.gz]")
  task :restore, [ :file ] do |_task, args|
    WyrmsHoard::Backup.run do
      file = WyrmsHoard::Backup.argument(args, :file, 'bin/rails "backup:restore[/path/to/wyrms-hoard-backup.tar.gz]"')
      puts WyrmsHoard::Backup::Restore.new(file:).call.report
    end
  end
end
