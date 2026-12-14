require "rails_helper"

# Spec 092 decisions 3 and 8 (ADR 0032 decision 1): every setting is read under WYRMS_HOARD_ and no old name has an
# effect, with no fallback and no warning (AC-3.1 to AC-3.3). The readers that take an environment are asked with
# each name; the rest are proved by the absence of an old read (AC-3.3). The old-name check excludes this file:
# its examples must name the old settings (spec 092 decision 11).
RSpec.describe "The old settings", type: :config do # rubocop:disable RSpec/DescribeClass -- a property of the readers
  it "opens the catalog under the new name only (AC-3.1, AC-3.2)", :aggregate_failures do
    expect(Catalog.public_in?("WYRMS_HOARD_PUBLIC_CATALOG" => "true")).to be(true)
    expect(Catalog.public_in?("COLLECTOR_PUBLIC_CATALOG" => "true")).to be(false)
  end

  it "turns on art matching under the new name only (AC-3.1, AC-3.2)", :aggregate_failures do
    expect(MTG::Art.enabled_in?("WYRMS_HOARD_MTG_ART_MATCHING" => "true")).to be(true)
    expect(MTG::Art.enabled_in?("COLLECTOR_MTG_ART_MATCHING" => "true")).to be(false)
  end

  it "reads the extra languages under the new name only (AC-3.1, AC-3.2)", :aggregate_failures do
    client = instance_double(MTG::Scryfall::Client)
    expect(MTG::Scryfall::Source.new(client:, env: { "WYRMS_HOARD_MTG_LANGUAGES" => "ja" }).languages).to include("ja")
    expect(MTG::Scryfall::Source.new(client:, env: { "COLLECTOR_MTG_LANGUAGES" => "ja" }).languages).not_to include("ja")
  end

  it "reads the build facts under the new names only (AC-3.7)", :aggregate_failures do
    new_facts = WyrmsHoard::BuildFacts.read(env: { "WYRMS_HOARD_VERSION" => "0.4.0" }, rails_env: "production")
    old_facts = WyrmsHoard::BuildFacts.read(env: { "COLLECTOR_VERSION" => "0.4.0" }, rails_env: "production")
    expect(new_facts.version).to eq("0.4.0")
    expect(old_facts.version).to be_nil
  end

  it "reads no COLLECTOR_ setting anywhere but the released currency migration (AC-3.3)" do
    reads = `git grep -n "COLLECTOR_" -- app config lib bin script .github Dockerfile compose.yaml ':!db/migrate'`.lines
    expect(reads).to be_empty
  end
end
