require 'open3'
require 'tmpdir'

RSpec.describe 'Local development configuration' do
  def boot(environment, override: true)
    Dir.mktmpdir do |root|
      environments = File.join(root, 'config', 'environments')
      FileUtils.mkdir_p(environments)
      File.write(File.join(environments, "#{environment}.rb"),
                 'Rails.application.configure { config.log_level = :warn }')
      if override
        File.write(File.join(environments, 'my.development.rb'),
                   'Rails.application.configure { config.log_level = :debug }')
      end

      script = <<~RUBY
        require 'rails'
        require 'action_controller/railtie'
        require 'jefferies_tube'

        def JefferiesTube.latest_rubygems_version
          JefferiesTube::VERSION
        end

        class TestApp < Rails::Application
          config.root = Dir.pwd
          config.eager_load = false
          config.assets = ActiveSupport::OrderedOptions.new
          config.assets.paths = []
        end

        TestApp.initialize!
        puts Logger::SEV_LABEL.fetch(Rails.logger.level)
      RUBY
      output, status = Open3.capture2e({ 'RAILS_ENV' => environment }, RbConfig.ruby,
                                     '-I', File.expand_path('../lib', __dir__), '-e', script, chdir: root)
      expect(status).to be_success, output
      output.lines.last.strip
    end
  end

  it 'applies local settings after development.rb' do
    expect(boot('development')).to eq('DEBUG')
  end

  it 'keeps development settings without a local file' do
    expect(boot('development', override: false)).to eq('WARN')
  end

  it 'ignores local development settings in test' do
    expect(boot('test')).to eq('WARN')
  end
end
