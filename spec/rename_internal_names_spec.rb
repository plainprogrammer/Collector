require "rails_helper"
require "rake"

# Spec 092 FR-2: the application's own module and directories carry the new name, and what an operator meets doesn't
# change in this step (AC-2.12). Pull request D's old-name check (script/old_name/check.rb) keeps the old forms out
# afterwards; this spec pins pull request B's outcome until then.
RSpec.describe "The internal names", type: :config do # rubocop:disable RSpec/DescribeClass -- a property of the tree
  it "is the WyrmsHoard module, from lib/wyrms_hoard (AC-2.1, AC-2.2)", :aggregate_failures do
    expect(Rails.application.class.module_parent_name).to eq("WyrmsHoard")
    expect(WyrmsHoard::BuildFacts::UPSTREAM_SOURCE).to start_with("https://github.com/plainprogrammer/")
    expect(Object.const_defined?(:Collector)).to be(false)
    expect(Rails.root.join("lib/wyrms_hoard")).to be_directory
    expect(Rails.root.join("lib/collector")).not_to exist
  end

  it "keeps the design system's files under wyrms_hoard/, with the logo files' names unchanged (AC-2.2, AC-2.3)", :aggregate_failures do
    %w[stylesheets fonts images].each do |kind|
      expect(Rails.root.join("app/assets/#{kind}/wyrms_hoard")).to be_directory
      expect(Rails.root.join("app/assets/#{kind}/collector")).not_to exist
    end
    expect(Rails.root.join("app/assets/images/wyrms_hoard/collector-mark.svg")).to exist
  end

  it "serves the fonts from the renamed directory, so no font URL 404s (AC-2.3)", :aggregate_failures do
    tokens = Rails.root.join("app/assets/stylesheets/wyrms_hoard/tokens.css").read
    expect(tokens).not_to include("/collector/")
    tokens.scan(%r{url\("/wyrms_hoard/([^"]+)"\)}).flatten.each do |font|
      expect(Rails.root.join("app/assets/fonts/wyrms_hoard", font)).to exist
    end
  end

  it "keeps the operator's command as it was until pull request C (AC-2.4)" do
    Rails.application.load_tasks unless Rake::Task.task_defined?("collector:user")
    expect(Rake::Task.task_defined?("collector:user")).to be(true)
  end
end
