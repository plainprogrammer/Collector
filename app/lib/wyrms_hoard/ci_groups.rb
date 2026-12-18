module WyrmsHoard
  # The groups `bin/ci` runs (spec 035 decision 4, spec 093 decision 2): all steps, the checks without RSpec, the whole
  # suite, one shard, the suite in one process, or the fast tier.
  # Development tooling, required by path; not autoloaded and not in the image.
  #
  # @see file:release-and-deploy.md
  module CiGroups
    Unknown = Class.new(ArgumentError)
    # The group a `bin/ci` command line asks for. +index+ and +total+ are set only for `rspec N/M`, where they are the
    # 1-based shard and the shard count; they are nil for every other group.
    Selection = Data.define(:group, :index, :total)
    FORMS = [ "bin/ci", "bin/ci checks", "bin/ci rspec", "bin/ci rspec N/M (1 <= N <= M)", "bin/ci rspec serial", "bin/ci fast" ].freeze

    # Reads the arguments after `bin/ci` into the group to run (spec 093 decision 2 adds `rspec serial` and `fast`).
    #
    # @param argv [Array<String>] the command-line arguments, without `bin/ci` itself
    # @return [Selection] the group (`:all`, `:checks`, `:rspec`, `:serial` or `:fast`) and, for a shard, its index and total
    # @raise [Unknown] when the arguments are not one of `FORMS`, including a shard N greater than M
    def self.parse(argv)
      case argv
      in [] then Selection.new(:all, nil, nil)
      in [ "checks" ] then Selection.new(:checks, nil, nil)
      in [ "rspec" ] then Selection.new(:rspec, nil, nil)
      in [ "rspec", %r{\A([1-9]\d*)/([1-9]\d*)\z} ] if $1.to_i <= $2.to_i then Selection.new(:rspec, $1.to_i, $2.to_i)
      in [ "rspec", "serial" ] then Selection.new(:serial, nil, nil)
      in [ "fast" ] then Selection.new(:fast, nil, nil)
      else raise Unknown, "Unknown CI group #{argv.join(' ').inspect}. Accepted: #{FORMS.join(', ')}"
      end
    end
  end
end
