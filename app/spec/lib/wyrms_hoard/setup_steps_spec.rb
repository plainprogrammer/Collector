require "rails_helper"
require Rails.root.join("lib/wyrms_hoard/setup_steps").to_s

# Spec 093 decision 8's `bin/setup --ci`: no database, and a clean-up that keeps tmp/cache.
RSpec.describe WyrmsHoard::SetupSteps do
# Runs the block in an empty directory, with or without a db/schema.rb.
def with_schema(present)
  Dir.mktmpdir do |dir|
    FileUtils.mkdir_p(File.join(dir, "db"))
    FileUtils.touch(File.join(dir, "db/schema.rb")) if present
    Dir.chdir(dir) { yield }
  end
end

  describe ".database_commands" do
    it "prepares no database with --ci (AC-5.1)" do
      expect(described_class.database_commands([ "--skip-server", "--ci" ])).to eq([])
    end

    it "keeps today's commands without --ci", :aggregate_failures do
      with_schema(true) do
        expect(described_class.database_commands([ "--skip-server" ]))
          .to eq([ "bin/rails db:prepare", "bin/rails db:test:prepare" ])
      end
      with_schema(false) do
        expect(described_class.database_commands([ "--skip-server" ])).to eq([ "bin/rails db:prepare" ])
      end
    end

    it "runs db:reset after db:prepare with --reset" do
      with_schema(true) do
        expect(described_class.database_commands([ "--reset" ]))
          .to eq([ "bin/rails db:prepare", "bin/rails db:reset", "bin/rails db:test:prepare" ])
      end
    end
  end

  describe ".clear_commands" do
    it "clears everything without --ci" do
      expect(described_class.clear_commands([ "--skip-server" ])).to eq([ "bin/rails log:clear tmp:clear", "rm -f log/test[0-9]*.log*" ])
    end

    it "leaves tmp/cache alone with --ci", :aggregate_failures do
      commands = described_class.clear_commands([ "--skip-server", "--ci" ])
      expect(commands).to eq([ "bin/rails log:clear tmp:sockets:clear tmp:screenshots:clear", "rm -f log/test[0-9]*.log*" ])
      expect(commands.join(" ")).not_to match(/tmp:clear|tmp:cache:clear/)
    end

    # Rails' log:clear knows only log/<environment>.log, so the workers' logs grew to about 400 MB in a checkout.
    it "removes the workers' logs, rotated ones too, and no other log (the implementation review's M2)", :aggregate_failures do
      Dir.mktmpdir do |dir|
        Dir.chdir(dir) do
          FileUtils.mkdir_p("log")
          command = described_class.clear_commands([ "--ci" ]).last
          expect(system(command)).to be(true) # nothing to remove yet
          FileUtils.touch(%w[log/test.log log/test2.log log/test2.log.0 log/test16.log log/development.log])

          expect(system(command)).to be(true)
          expect(Dir.children("log")).to contain_exactly("test.log", "development.log")
        end
      end
    end
  end
end
