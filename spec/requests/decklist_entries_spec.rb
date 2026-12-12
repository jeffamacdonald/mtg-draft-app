require "rails_helper"

RSpec.describe DecklistEntriesController, type: :request do
  let(:draft) { create(:draft, status: DraftStatus.active) }
  let(:user) { create(:user) }
  let(:draft_participant) { create(:draft_participant, draft:) }
  let(:cube_card) { create(:cube_card, cube: draft.cube) }

  before { sign_in user }

  describe "POST #create" do
    it "adds the card and refreshes the decklist and search result" do
      expect {
        post draft_participant_decklist_entries_path(draft_participant), params: { cube_card_id: cube_card.id }, as: :turbo_stream
      }.to change(DecklistEntry, :count).by(1)

      expect(response.body).to include(%(<turbo-stream action="replace" target="decklist">))
      expect(response.body).to include(%(<turbo-stream action="remove" target="search_result_#{cube_card.id}">))
    end

    it "is forbidden for a cube card once the draft is complete" do
      draft.update!(status: DraftStatus.completed)

      post draft_participant_decklist_entries_path(draft_participant), params: { cube_card_id: cube_card.id }, as: :turbo_stream

      expect(response).to have_http_status(:forbidden)
      expect(DecklistEntry.count).to eq(0)
    end
  end

  describe "DELETE #destroy" do
    let!(:entry) do
      Decklist.create!(draft_participant:, user:).entries.create!(cube_card:, source: "added", zone: "side", column: 0, position: 0)
    end

    it "removes the user's added entry" do
      expect { delete draft_participant_decklist_entry_path(draft_participant, entry), as: :turbo_stream }
        .to change(DecklistEntry, :count).by(-1)
    end

    it "does not remove another user's entry" do
      sign_out user
      sign_in create(:user)

      expect { delete draft_participant_decklist_entry_path(draft_participant, entry), as: :turbo_stream }
        .to raise_error(ActiveRecord::RecordNotFound)
      expect(DecklistEntry.count).to eq(1)
    end
  end
end
