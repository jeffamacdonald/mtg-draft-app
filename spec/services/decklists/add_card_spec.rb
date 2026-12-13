require "rails_helper"

RSpec.describe Decklists::AddCard do
  let(:draft) { create(:draft, status: DraftStatus.active) }
  let(:owner) { create(:user) }
  let(:draft_participant) { create(:draft_participant, draft:, user: owner) }
  let(:cube_card) { create(:cube_card, cube: draft.cube) }

  def decklist_for(user)
    Decklist.create!(draft_participant:, user:)
  end

  describe "a cube card" do
    it "adds it to the end of the queue on the participant's own list" do
      create(:queued_pick, draft_participant:, cube_card: create(:cube_card, cube: draft.cube), priority_number: 1)

      expect { described_class.call(decklist: decklist_for(owner), cube_card_id: cube_card.id) }
        .to change { draft_participant.queued_picks.count }.by(1)

      expect(draft_participant.queued_picks.find_by(cube_card:).priority_number).to eq(2)
      expect(DecklistEntry.sole).to have_attributes(cube_card:, source: "placed", zone: "main")
    end

    it "adds an entry in the main deck cmc column on someone else's list" do
      decklist = decklist_for(create(:user))

      expect { described_class.call(decklist:, cube_card_id: cube_card.id) }.not_to change(QueuedPick, :count)

      entry = decklist.entries.sole
      expect([ entry.cube_card, entry.source, entry.zone, entry.column ]).to eq([ cube_card, "added", "main", cube_card.custom_cmc.clamp(0, 7) ])
    end

    it "refuses a card that has been picked" do
      create(:participant_pick, draft_participant: create(:draft_participant, draft:), cube_card:)

      expect { described_class.call(decklist: decklist_for(owner), cube_card_id: cube_card.id) }
        .to raise_error(described_class::NotAllowed)
    end

    it "refuses a card from another cube" do
      expect { described_class.call(decklist: decklist_for(owner), cube_card_id: create(:cube_card).id) }
        .to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe "a basic land" do
    before { create(:card, name: "Forest", color_identity: [ "L" ], default_set: "leb") }

    it "adds an entry even on the participant's own list, and allows copies" do
      decklist = decklist_for(owner)

      2.times { described_class.call(decklist:, basic_land: "Forest") }

      expect(decklist.entries.map(&:name)).to eq(%w[Forest Forest])
      expect(decklist.entries.map(&:zone).uniq).to eq([ "main" ])
      expect(QueuedPick.count).to eq(0)
    end

    it "switches a land that isn't the Beta printing to Beta" do
      Card.find_by(name: "Forest").update!(default_set: "mdd")
      beta = Clients::ScryfallCard.new(name: "Forest", set: "leb", image_uri: "https://example.com/beta.jpg", cmc: 0,
        type_line: "Basic Land — Forest", color_identity: [])
      scryfall = instance_double(Clients::Scryfall)
      allow(Clients::Scryfall).to receive(:new).and_return(scryfall)
      allow(scryfall).to receive(:get_card).with("Forest", "leb").and_return(beta)

      entry = described_class.call(decklist: decklist_for(owner), basic_land: "Forest")

      expect(entry.card).to have_attributes(default_set: "leb", default_image: "https://example.com/beta.jpg")
    end

    it "refuses an unknown land" do
      expect { described_class.call(decklist: decklist_for(owner), basic_land: "Wastes") }
        .to raise_error(described_class::NotAllowed)
    end
  end

  context "once the draft is complete" do
    before do
      create(:card, name: "Forest", color_identity: [ "L" ], default_set: "leb")
      draft.update!(status: DraftStatus.completed)
    end

    it "refuses a cube card" do
      expect { described_class.call(decklist: decklist_for(owner), cube_card_id: cube_card.id) }
        .to raise_error(described_class::NotAllowed)
    end

    it "still allows a basic land" do
      expect { described_class.call(decklist: decklist_for(owner), basic_land: "Forest") }.to change(DecklistEntry, :count).by(1)
    end
  end
end
