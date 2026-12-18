require "rails_helper"

# `.ruby-version` stays at the repository root, where CI, mise and the hooks read it, but the image is built from app/
# and can't see it, so the Dockerfile names the version again (spec 095 decision 6, AC-5.2). The two must not drift.
RSpec.describe "The Ruby version pinned twice", type: :model do
  it "is the root .ruby-version in the Dockerfile's RUBY_VERSION" do
    pinned = RepositoryRoot.path(".ruby-version").read.strip.delete_prefix("ruby-")
    declared = Rails.root.join("Dockerfile").read[/^ARG RUBY_VERSION=(\S+)$/, 1]

    expect(declared).to eq(pinned)
  end
end
