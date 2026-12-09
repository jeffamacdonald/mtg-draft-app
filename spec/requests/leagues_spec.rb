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

  it "saves how many drafts count" do
    post leagues_path, params: { league: { name: "Winter League", counted_drafts: "3" } }

    expect(League.find_by!(name: "Winter League").counted_drafts).to eq(3)
  end

  it "counts all drafts when the limit is left blank" do
    post leagues_path, params: { league: { name: "Winter League", counted_drafts: "" } }

    expect(League.find_by!(name: "Winter League").counted_drafts).to be_nil
  end

  it "rejects a counted drafts value that is not a positive whole number" do
    [ "0", "-1", "2.5", "abc" ].each do |value|
      post leagues_path, params: { league: { name: "Winter League", counted_drafts: value } }

      expect(response).to have_http_status(:unprocessable_entity)
    end
    expect(League.count).to eq(0)
  end

  describe "championship" do
    let(:league) { create(:league) }
    let(:draft) { create(:draft, league:, status: DraftStatus.completed) }

    before { create_list(:draft_participant, 4, draft:) }

    it "shows the championship standings above the leaderboard and marks the league completed" do
      Tournaments::Create.call(draft:, kind: "swiss", swiss_rounds: 2, championship: true)

      get league_path(league)

      expect(response.body).to include("Championship Standings (In progress)", "Completed")
      expect(response.body.index("Championship Standings")).to be < response.body.index("Leaderboard")
    end

    it "shows the latest round of a single elimination championship" do
      Tournaments::Create.call(draft:, kind: "single_elimination", championship: true)

      get league_path(league)

      expect(response.body).to include("Championship Semifinals")
    end

    it "shows no championship card for an active league" do
      get league_path(league)

      expect(response.body).not_to include("Championship")
      expect(response.body).to include("Active")
    end
  end

  it "lets a draft be created in a league" do
    league = create(:league)
    cube = create(:cube, owner: user)

    post drafts_path, params: { draft: { name: "D", rounds: 3, cube_id: cube.id, league_id: league.id, transfers_allowed: false } }

    expect(Draft.last.league).to eq(league)
  end
end
