require "rails_helper"
require "open3"

# Spec 093 decision 4: each RSpec worker names its own databases, Active Storage root, catalog dir and log after
# TEST_ENV_NUMBER, and worker 1 keeps today's names. Each example boots a fresh test-environment process.
RSpec.describe "the test worker's state names (spec 093 decision 4)", type: :model do
  def runner_code = <<~RUBY
    c = ActiveRecord::Base.configurations
    names = %w[primary prices].map { |n| c.configs_for(env_name: "test", name: n).database }
    puts names, ActiveStorage::Blob.service.root, Rails.configuration.x.catalog_download_dir, Rails.application.config.paths["log"].first
  RUBY

  def boot(number)
    env = { "RAILS_ENV" => "test", "TEST_ENV_NUMBER" => number }
    Open3.capture2e(env, Rails.root.join("bin/rails").to_s, "runner", runner_code, chdir: Rails.root.to_s)
  end

  def relative(lines) = lines.split("\n").last(5).map { it.delete_prefix("#{Rails.root}/") }

  it "keeps worker 1's names", :aggregate_failures do
    output, status = boot("")
    expect(status).to be_success, output
    expect(relative(output)).to eq(%w[storage/test.sqlite3 storage/test_prices.sqlite3 tmp/storage tmp/catalog log/test.log])
  end

  it "suffixes worker 3's names", :aggregate_failures do
    output, status = boot("3")
    expect(status).to be_success, output
    expect(relative(output)).to eq(%w[storage/test3.sqlite3 storage/test3_prices.sqlite3 tmp/storage3 tmp/catalog3 log/test3.log])
  end

  it "stops boot on a bad number, naming TEST_ENV_NUMBER", :aggregate_failures do
    output, status = boot("1")
    expect(status).not_to be_success
    expect(output).to include("TEST_ENV_NUMBER")
  end

  it "keeps the scratch images of two specs out of the shared tmp directory", :aggregate_failures do
    %w[spec/models/mtg/art/decoder_spec.rb spec/system/art_fingerprint_spec.rb].each do |file|
      text = Rails.root.join(file).read
      expect(text).not_to include("tmp/decoder-spec"), file
      expect(text).not_to include("tmp/art-agreement-spec"), file
    end
  end
end
