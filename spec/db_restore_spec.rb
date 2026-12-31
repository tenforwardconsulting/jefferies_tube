require 'rake'
require 'shellwords'
require_relative '../lib/jefferies_tube/postgresql_backup_adapter'

RSpec.describe 'db:restore' do
  let(:commands) { [] }

  around do |example|
    Rake.with_application do
      load File.expand_path('../lib/tasks/db.rake', __dir__)
      example.run
    end
  end

  before do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with('FILE').and_return('archive.dump')
    allow_any_instance_of(PostgresqlBackupAdapter).to receive(:db_config) do |_, key|
      'example' if key == 'database'
    end
    allow_any_instance_of(PostgresqlBackupAdapter).to receive(:`) do |_, command|
      commands << Shellwords.split(command)
    end
  end

  def restore(jobs)
    allow(ENV).to receive(:[]).with('RESTORE_JOBS').and_return(jobs)
    Rake::Task['db:restore'].invoke
  end

  it 'keeps the serial restore command by default' do
    restore(nil)
    expect(commands).to eq [%w[pg_restore --verbose --clean --no-acl --no-owner -d example archive.dump]]
  end

  it 'passes an explicit job count to pg_restore' do
    restore('4')
    expect(commands).to eq [%w[pg_restore --verbose --clean --no-acl --no-owner -j 4 -d example archive.dump]]
  end

  ['', '0', '-1', '1.5', '2 extra'].each do |value|
    it "rejects RESTORE_JOBS=#{value.inspect} before running pg_restore" do
      expect { restore(value) }.to raise_error(ArgumentError, /RESTORE_JOBS/)
      expect(commands).to be_empty
    end
  end
end

RSpec.describe 'Capistrano db:restore' do
  let(:cap) { double('Capistrano', roles: [:app], release_path: '/release', fetch: 'staging').extend(Rake::DSL) }

  around do |example|
    Rake.with_application { example.run }
  end

  before do
    path = File.expand_path('../lib/jefferies_tube/capistrano/db.rb', __dir__)
    cap.instance_eval(File.read(path), path)
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with('FILE').and_return('local/archive.dump')
    allow(cap).to receive(:on).and_yield(:host)
    allow(cap).to receive(:within).and_yield
    allow(cap).to receive(:upload!)
  end

  it 'does not send an empty job count by default' do
    allow(ENV).to receive(:[]).with('RESTORE_JOBS').and_return(nil)
    expect(cap).to receive(:execute).with(:rake, 'db:restore', 'RAILS_ENV=staging',
                                         'FILE=/release/db/backups/archive.dump')
    Rake::Task['db:restore'].invoke
  end

  it 'forwards the job count to the remote Rake task' do
    allow(ENV).to receive(:[]).with('RESTORE_JOBS').and_return('3')
    expect(cap).to receive(:execute).with(:rake, 'db:restore', 'RAILS_ENV=staging',
                                         'FILE=/release/db/backups/archive.dump', 'RESTORE_JOBS=3')
    Rake::Task['db:restore'].invoke
  end

  it 'rejects an invalid job count before uploading the file' do
    allow(ENV).to receive(:[]).with('RESTORE_JOBS').and_return('3 extra')
    expect(cap).not_to receive(:upload!)
    expect { Rake::Task['db:restore'].invoke }.to raise_error(ArgumentError, /RESTORE_JOBS/)
  end
end
