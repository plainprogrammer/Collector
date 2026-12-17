require "rails_helper"
require "open3"

# The support helper that guard specs read the repository root through (spec 095 decision 11, AC-4.6). It lives
# outside spec/support/ so the examples are registered once.
RSpec.describe RepositoryRoot do
  describe ".dir" do
    it "is the repository root as a directory, on both sides of the move (AC-4.6)" do
      toplevel, = Open3.capture2({ "GIT_DIR" => nil, "GIT_WORK_TREE" => nil }, "git", "rev-parse", "--show-toplevel",
                                 chdir: Rails.root.to_s)

      expect(described_class.dir).to be_a(Pathname).and have_attributes(realpath: Pathname(toplevel.strip).realpath)
    end
  end

  describe ".path" do
    it "raises with the absolute path it looked for when the file is missing (AC-4.6)", :aggregate_failures do
      expected = described_class.dir.join("no/such/file.yml").to_s

      expect { described_class.path("no", "such", "file.yml") }
        .to raise_error(RuntimeError, "expected #{expected} in the repository root")
    end

    it "returns the path of a file that exists" do
      expect(described_class.path(".git")).to eq(described_class.dir.join(".git"))
    end
  end
end
