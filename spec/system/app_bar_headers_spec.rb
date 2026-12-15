require "rails_helper"

# Spec 092 AC-6.3: the brand app bar (sign-in, first run, the licences page) and the visitor's header have no
# five-link navigation, so only the phone rule applies: the text wordmark from 640px, the mark alone below it.
RSpec.describe "The headers without a signed-in collector", type: :system do
  include DesignSystemProbe

  before { visit new_session_path }

  [ [ 640, true ], [ 639, false ] ].each do |width, text|
    it "shows #{text ? "the text wordmark" : "the mark alone"} in the brand app bar at #{width}px" do
      open_in_narrow_frame(new_session_path, width:, ready: ".c-appbar", height: 900)
      within_narrow_frame { expect(logo).to eq("wordmark" => text, "mark" => !text) }
    end

    it "shows #{text ? "the text wordmark" : "the mark alone"} in the visitor's header at #{width}px", :public_catalog do
      open_in_narrow_frame(catalog_entries_path, width:, ready: ".c-appbar", height: 900)
      within_narrow_frame { expect(logo).to eq("wordmark" => text, "mark" => !text) }
    end
  end

  [ 320, 360 ].each do |width|
    it "doesn't overflow the brand app bar or the visitor's header at #{width}px", :aggregate_failures, :public_catalog do
      [ new_session_path, catalog_entries_path ].each do |path|
        open_in_narrow_frame(path, width:, ready: ".c-appbar", height: 900)
        within_narrow_frame { expect(evaluate("const a = document.querySelector('.c-appbar'); return a.scrollWidth <= a.clientWidth")).to be(true), path }
      end
    end
  end
end
