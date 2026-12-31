require_relative '../jefferies_tube/database_backup'
require_relative '../jefferies_tube/postgresql_backup_adapter'

namespace :db do
  desc 'restore a backup. Defaults to "db/backups/latest.dump". options: FILE=path/to/backup.dump RESTORE_JOBS=4'
  task :restore do
    # Only supports Postgresql for now
    file = ENV['FILE'] || "db/backups/latest.dump"
    adapter = PostgresqlBackupAdapter.new(restore_jobs: ENV['RESTORE_JOBS'])
    DatabaseBackup.new(adapter).restore(file)
  end

  desc 'Capture a database backup'
  task :backup do
    # Only supports Postgresql for now
    DatabaseBackup.new(PostgresqlBackupAdapter.new).create
  end

  namespace :backup do
    task :daily do
      DatabaseBackup.new(PostgresqlBackupAdapter.new).create_rotated(DatabaseBackup::Frequency::DAILY)
    end

    task :hourly do
      DatabaseBackup.new(PostgresqlBackupAdapter.new).create_rotated(DatabaseBackup::Frequency::HOURLY)
    end
  end
end
