require "rails_helper"

RSpec.describe "Leagues", type: :request do
  let(:user) { create(:user) }

  before { sign_in user }

  it "creates a league and shows its leaderboard" do
    post leagues_path, params: { league: { name: "Winter League" } }

    league = League.find_by!(name: "Winter League")
    expect(response).to redirect_to(league_path(league))
    follow_redirect!
    expect(response.body).to include("Winter League", "Leaderboard")
  end

  it "rejects a blank name" do
    post leagues_path, params: { league: { name: "" } }

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it "lets a draft be created in a league" do
    league = create(:league)
    cube = create(:cube, owner: user)

    post drafts_path, params: { draft: { name: "D", rounds: 3, cube_id: cube.id, league_id: league.id, transfers_allowed: false } }

    expect(Draft.last.league).to eq(league)
  end
end
