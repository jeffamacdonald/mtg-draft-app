require "rails_helper"

RSpec.describe DecklistsController, type: :request do
  let(:user) { create(:user) }
  let(:draft_participant) { create(:draft_participant) }
  let(:cube_cards) { create_list(:cube_card, 2) }

  before do
    sign_in user
    cube_cards.each { |cube_card| create(:participant_pick, draft_participant:, cube_card:) }
  end

  describe "PATCH #update" do
    it "creates the user's decklist and saves the column order" do
      ids = cube_cards.map(&:id).reverse

      expect {
        patch draft_participant_decklist_path(draft_participant), params: { zone: "main", column: 2, cube_card_ids: ids }, as: :json
      }.to change(Decklist, :count).by(1)

      expect(response).to be_successful
      entries = Decklist.last.entries.order(:position)
      expect(entries.map(&:cube_card_id)).to eq(ids)
      expect(entries.map { |e| [ e.zone, e.column ] }.uniq).to eq([ [ "main", 2 ] ])
    end

    it "ignores cards outside the pool" do
      other = create(:cube_card)

      patch draft_participant_decklist_path(draft_participant), params: { zone: "side", column: 0, cube_card_ids: [ other.id ] }, as: :json

      expect(DecklistEntry.count).to eq(0)
    end
  end

  describe "Decklists::Layout" do
    it "puts unsorted cards in the sideboard column for their cmc" do
      cube_cards.first.update!(custom_cmc: 0)
      cube_cards.last.update!(custom_cmc: 9)

      layout = Decklists::Layout.call(draft_participant:, user:)

      expect(layout["side"][0]).to eq([ cube_cards.first ])
      expect(layout["side"][7]).to eq([ cube_cards.last ])
      expect(layout["main"].flatten).to be_empty
    end
  end
end
