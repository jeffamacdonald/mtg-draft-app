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
        patch draft_participant_decklist_path(draft_participant), params: { zone: "main", column: 2, items: ids.map(&:to_s) }, as: :json
      }.to change(Decklist, :count).by(1)

      expect(response).to be_successful
      entries = Decklist.last.entries.order(:position)
      expect(entries.map(&:cube_card_id)).to eq(ids)
      expect(entries.map { |e| [ e.zone, e.column ] }.uniq).to eq([ [ "main", 2 ] ])
    end

    it "ignores cards outside the pool" do
      other = create(:cube_card)

      patch draft_participant_decklist_path(draft_participant), params: { zone: "side", column: 0, items: [ other.id ] }, as: :json

      expect(DecklistEntry.count).to eq(0)
    end
  end

  describe "Decklists::Layout" do
    it "puts unsorted cards in the sideboard column for their cmc" do
      cube_cards.first.update!(custom_cmc: 0)
      cube_cards.last.update!(custom_cmc: 9)

      layout = Decklists::Layout.call(draft_participant:, user:).zones

      expect(layout["side"][0]).to eq([ cube_cards.first ])
      expect(layout["side"][7]).to eq([ cube_cards.last ])
      expect(layout["main"].flatten).to be_empty
    end
  end

  describe "queued cards" do
    let(:owner) { draft_participant.user }
    let(:queued_card) { create(:cube_card) }

    before { create(:queued_pick, draft_participant:, cube_card: queued_card, priority_number: 1) }

    it "shows them to the owner as unowned, in the sideboard" do
      layout = Decklists::Layout.call(draft_participant:, user: owner)

      expect(layout.zones["side"].flatten).to include(queued_card)
      expect(layout.unowned_ids).to eq(Set[queued_card.id])
    end

    it "links them to the queue modal on the picks page" do
      sign_out user
      sign_in owner
      get picks_draft_participant_path(draft_participant)

      expect(response.body).to include(ERB::Util.html_escape(new_queued_pick_path(cube_card_id: queued_card.id, draft_participant_id: draft_participant.id)))
    end

    it "hides them from other users" do
      layout = Decklists::Layout.call(draft_participant:, user:)

      expect(layout.zones["side"].flatten).not_to include(queued_card)
    end

    it "drops them once another participant picks them" do
      create(:participant_pick, draft_id: draft_participant.draft_id, draft_participant: create(:draft_participant, draft: draft_participant.draft), cube_card: queued_card)

      layout = Decklists::Layout.call(draft_participant:, user: owner)

      expect(layout.zones.values.flatten(2)).not_to include(queued_card)
    end

    it "treats them as owned once the participant picks them" do
      create(:participant_pick, draft_participant:, cube_card: queued_card)

      layout = Decklists::Layout.call(draft_participant:, user: owner)

      expect(layout.zones["side"].flatten).to include(queued_card)
      expect(layout.unowned_ids).to be_empty
    end

    it "drops queued and added cards, but keeps basic lands, once the draft is complete" do
      added = create(:cube_card, cube: draft_participant.draft.cube)
      other_list = Decklist.create!(draft_participant:, user:)
      other_list.entries.create!(cube_card: added, source: "added", zone: "side", column: 0, position: 0)
      other_list.entries.create!(card: create(:card, name: "Island"), source: "added", zone: "main", column: 0, position: 0)
      draft_participant.draft.update!(status: DraftStatus.completed)

      owner_layout = Decklists::Layout.call(draft_participant:, user: owner)
      user_layout = Decklists::Layout.call(draft_participant:, user:)

      expect(owner_layout.zones.values.flatten(2)).not_to include(queued_card)
      expect(user_layout.zones.values.flatten(2)).not_to include(added)
      expect(user_layout.zones["main"][0].map(&:name)).to eq([ "Island" ])
    end

    it "lets only the owner place them" do
      sign_out user
      sign_in owner
      patch draft_participant_decklist_path(draft_participant), params: { zone: "main", column: 0, items: [ queued_card.id ] }, as: :json
      expect(DecklistEntry.count).to eq(1)

      sign_out owner
      sign_in user
      patch draft_participant_decklist_path(draft_participant), params: { zone: "main", column: 0, items: [ queued_card.id ] }, as: :json
      expect(DecklistEntry.count).to eq(1)
    end
  end

  describe "GET #search" do
    let(:draft) { draft_participant.draft }
    let!(:match) { create(:cube_card, cube: draft.cube, card: create(:card, name: "Lightning Bolt")) }
    let!(:picked) { create(:cube_card, cube: draft.cube, card: create(:card, name: "Lightning Helix")) }

    before { create(:participant_pick, draft_participant: create(:draft_participant, draft:), cube_card: picked) }

    it "lists unpicked cube cards and basic lands matching the query" do
      get search_draft_participant_decklist_path(draft_participant), params: { q: "li" }

      expect(response.body).to include("Lightning Bolt")
      expect(response.body).not_to include("Lightning Helix")
    end

    it "offers basic lands" do
      get search_draft_participant_decklist_path(draft_participant), params: { q: "for" }

      expect(response.body).to include("Forest")
    end

    it "returns nothing for a short query" do
      get search_draft_participant_decklist_path(draft_participant), params: { q: "l" }

      expect(response.body).not_to include("Lightning Bolt")
    end

    it "only offers basic lands once the draft is complete" do
      draft.update!(status: DraftStatus.completed)

      get search_draft_participant_decklist_path(draft_participant), params: { q: "for" }
      expect(response.body).to include("Forest")

      get search_draft_participant_decklist_path(draft_participant), params: { q: "li" }
      expect(response.body).not_to include("Lightning Bolt")
    end
  end

  describe "added cards in the layout" do
    it "shows an added card as unowned and basic lands as plain entries" do
      added = create(:cube_card, cube: draft_participant.draft.cube)
      decklist = Decklist.create!(draft_participant:, user:)
      decklist.entries.create!(cube_card: added, source: "added", zone: "main", column: 1, position: 0)
      decklist.entries.create!(card: create(:card, name: "Island"), source: "added", zone: "main", column: 0, position: 0)

      layout = Decklists::Layout.call(draft_participant:, user:)

      expect(layout.zones["main"][1]).to eq([ added ])
      expect(layout.zones["main"][0].map(&:name)).to eq([ "Island" ])
      expect(layout.unowned_ids).to eq(Set[added.id])
    end

    it "lets a basic land be sorted by its entry key" do
      decklist = Decklist.create!(draft_participant:, user:)
      entry = decklist.entries.create!(card: create(:card, name: "Island"), source: "added", zone: "side", column: 0, position: 0)

      patch draft_participant_decklist_path(draft_participant), params: { zone: "main", column: 3, items: [ "entry:#{entry.id}" ] }, as: :json

      expect(entry.reload.attributes.values_at("zone", "column")).to eq([ "main", 3 ])
    end
  end

  describe "GET #metrics" do
    let(:draft) { draft_participant.draft }

    it "measures the pool by default" do
      get metrics_draft_participant_decklist_path(draft_participant)

      expect(response.body).to include("2 cards")
    end

    it "measures the user's own main deck" do
      decklist = Decklist.create!(draft_participant:, user:)
      decklist.entries.create!(cube_card: cube_cards.first, zone: "main", column: 0, position: 0)

      get metrics_draft_participant_decklist_path(draft_participant, scope: "main")

      expect(response.body).to include("1 cards")
    end
  end
end
