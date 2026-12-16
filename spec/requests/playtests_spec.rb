require "rails_helper"

RSpec.describe PlaytestsController, type: :request do
  let(:draft) { create(:draft) }
  let(:user) { create(:user) }
  let!(:draft_participant) { create(:draft_participant, draft:, user:) }
  let!(:opponent) { create(:draft_participant, draft:) }
  let(:cube_card) { create(:cube_card) }

  before { sign_in user }

  describe "GET #show" do
    it "renders without the navbar or footer and loads the main zone" do
      create(:participant_pick, draft_participant:, cube_card:)
      patch draft_participant_decklist_path(draft_participant), params: { zone: "main", column: 0, items: [ cube_card.id ] }, as: :json

      get draft_participant_playtest_path(draft_participant)

      expect(response).to be_successful
      expect(response.body).to include(cube_card.card.name)
      expect(response.body).not_to include("app-footer")
    end

    it "includes the chosen opponent's deck" do
      get draft_participant_playtest_path(draft_participant, opponent_id: opponent.id)

      expect(response).to be_successful
      expect(response.body).to include(CGI.escapeHTML(opponent.display_name.to_json))
    end

    it "is limited to participants of the draft" do
      sign_in create(:user)

      get draft_participant_playtest_path(draft_participant)

      expect(response).to redirect_to(drafts_path)
    end
  end
end
