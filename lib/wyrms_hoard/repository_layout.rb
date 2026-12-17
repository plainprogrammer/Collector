module WyrmsHoard
  module RepositoryLayout
    Unknown = Class.new(StandardError) # a summary comment is written in T1 (the comment ratchet judges it)
    def self.of(repo, ref) = raise(NotImplementedError)
    def self.of_checkout(dir) = raise(NotImplementedError)
  end
end
