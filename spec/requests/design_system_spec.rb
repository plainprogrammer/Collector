require "rails_helper"

RSpec.describe "Design system assets", type: :request do
  before { sign_in_as(create(:user)) }

  it "links tokens before components before additions", :aggregate_failures do
    get catalog_entries_path

    body = response.body
    tokens = body.index("wyrms_hoard/tokens")
    expect(tokens).to be < body.index("wyrms_hoard/components")
    expect(body.index("wyrms_hoard/components")).to be < body.index("wyrms_hoard/additions")
    expect(body).to include('<body class="c-shell c-shell--footed">', "viewport-fit=cover")
  end

  it "serves every font file" do
    %w[fraunces-latin-600-normal ibm-plex-sans-latin-400-normal ibm-plex-sans-latin-600-normal ibm-plex-mono-latin-400-normal]
      .each do |font|
        get ActionController::Base.helpers.asset_path("wyrms_hoard/#{font}.woff2")
        expect(response).to have_http_status(:ok)
      end
  end
end
