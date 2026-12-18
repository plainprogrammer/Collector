require "rails_helper"

# The image is built from app/, which has no LICENSE of its own unless one is copied there, so the Dockerfile's
# `COPY . .` carries the licence text into /rails only through this copy (spec 095 decision 10, AC-5.1, AC-5.2).
RSpec.describe "The licence text the image carries", type: :model do
  it "is the same file as the repository root's, byte for byte (AC-5.1)" do
    expect(Rails.root.join("LICENSE").binread).to eq(RepositoryRoot.path("LICENSE").binread)
  end

  it "reaches the image because the Dockerfile copies the whole build context into /rails (AC-5.1)", :aggregate_failures do
    dockerfile = Rails.root.join("Dockerfile").read

    expect(dockerfile).to match(/^COPY \. \.$/)
    expect(Rails.root.join(".dockerignore").readlines(chomp: true).map(&:strip)).not_to include("/LICENSE", "LICENSE")
  end
end
