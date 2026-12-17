module RepositoryRoot
  def self.dir = raise(NotImplementedError)
  def self.path(*parts) = raise(NotImplementedError)
end
