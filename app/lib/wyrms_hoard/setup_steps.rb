module WyrmsHoard
  # The database and clean-up commands bin/setup runs; `--ci` drops the database ones and keeps tmp/cache (spec 093
  # decision 8). Required by path from bin/setup; not autoloaded.
  module SetupSteps
    # Removes the RSpec workers' logs, `test2.log` and up with their rotated files. Rails' `log:clear` knows only
    # `log/<environment>.log`, and each of the others grows to the 100 MB rotation limit twice over.
    CLEAR_WORKER_LOGS = "rm -f log/test[0-9]*.log*"

    # The commands that prepare the development and test databases, in the order bin/setup ran them before `--ci`.
    # Reads `db/schema.rb` relative to the working directory (bin/setup chdirs to the app root).
    #
    # @param argv [Array<String>] bin/setup's arguments
    # @return [Array<String>] commands to run in order; none with `--ci`
    def self.database_commands(argv)
      return [] if argv.include?("--ci")

      commands = [ "bin/rails db:prepare" ]
      commands << "bin/rails db:reset" if argv.include?("--reset")
      # db:prepare already creates the test database in development; loading the schema into it needs a
      # db/schema.rb, which exists once there are migrations.
      commands << "bin/rails db:test:prepare" if File.exist?("db/schema.rb")
      commands
    end

    # The clean-up commands. `--ci` clears sockets and screenshots but not `tmp/cache`, which a CI run reuses
    # (`tmp:clear` would also run `tmp:cache:clear`).
    #
    # @param argv [Array<String>] bin/setup's arguments
    # @return [Array<String>] commands to run in order; with `--ci`, none clears tmp/cache
    def self.clear_commands(argv)
      return [ "bin/rails log:clear tmp:sockets:clear tmp:screenshots:clear", CLEAR_WORKER_LOGS ] if argv.include?("--ci")

      [ "bin/rails log:clear tmp:clear", CLEAR_WORKER_LOGS ]
    end
  end
end
