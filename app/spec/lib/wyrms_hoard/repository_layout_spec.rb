require "rails_helper"
require "tmpdir"
require Rails.root.join("lib/wyrms_hoard/repository_layout").to_s

# Which layout a commit or a checkout has (spec 095 decision 11, AC-4.7): the app in `app/`, or at the root.
RSpec.describe WyrmsHoard::RepositoryLayout, :git_sandbox do
  let(:dir) { File.realpath(Dir.mktmpdir("repository_layout")) }

  after { FileUtils.remove_entry(dir) }

  describe ".of" do
    it "returns app/ for a commit that holds app/Gemfile (AC-4.7)" do
      repo = new_repo(File.join(dir, "repo"), extra_files: { "app/Gemfile" => "" })

      expect(described_class.of(repo, "HEAD")).to eq("app/")
    end

    it "returns an empty prefix for a commit that holds Gemfile at its root (AC-4.7)" do
      repo = new_repo(File.join(dir, "repo"), extra_files: { "Gemfile" => "" })

      expect(described_class.of(repo, "HEAD")).to eq("")
    end

    it "raises Unknown for a commit with neither, naming the ref (AC-4.7)" do
      repo = new_repo(File.join(dir, "repo"), extra_files: { "README" => "" })

      expect { described_class.of(repo, "HEAD") }.to raise_error(described_class::Unknown, /HEAD/)
    end

    it "ignores the GIT_* variables of an enclosing hook" do
      repo = new_repo(File.join(dir, "repo"), extra_files: { "app/Gemfile" => "" })
      other = new_repo(File.join(dir, "other"), extra_files: { "Gemfile" => "" })
      previous = ENV.slice("GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_COMMON_DIR")
      ENV.update("GIT_DIR" => File.join(other, ".git"), "GIT_WORK_TREE" => other)

      expect(described_class.of(repo, "HEAD")).to eq("app/")
    ensure
      %w[GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR].each { ENV[it] = previous&.fetch(it, nil) }
    end
  end

  describe ".of_checkout" do
    def touch(path)
      FileUtils.mkdir_p(File.dirname(File.join(dir, path)))
      File.write(File.join(dir, path), "")
    end

    it "answers from the working tree (AC-4.7)", :aggregate_failures do
      touch("app/bin/ci")
      expect(described_class.of_checkout(dir)).to eq("app/")
      FileUtils.rm_rf(File.join(dir, "app"))
      touch("bin/ci")
      expect(described_class.of_checkout(dir)).to eq("")
    end

    it "raises Unknown for a directory with neither, naming it (AC-4.7)" do
      expect { described_class.of_checkout(dir) }.to raise_error(described_class::Unknown, /#{Regexp.escape(dir)}/)
    end
  end
end
