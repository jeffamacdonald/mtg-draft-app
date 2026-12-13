require "rails_helper"

RSpec.describe DeckSubmissions::Submit do
  let(:draft) { create(:draft, status: DraftStatus.completed) }
  let(:owner) { create(:user) }
  let(:draft_participant) { create(:draft_participant, draft:, user: owner) }
  let(:cube_cards) { create_list(:cube_card, 3, cube: draft.cube) }

  before { cube_cards.each { |cube_card| create(:participant_pick, draft_participant:, cube_card:) } }

  # Puts the cards in the owner's main deck, plus basic lands to reach the given size
  def build_main_deck(size, user: owner)
    decklist = Decklist.create!(draft_participant:, user:)
    cube_cards.each.with_index { |cube_card, i| decklist.entries.create!(cube_card:, zone: "main", column: 0, position: i) }
    forest = create(:card, name: "Forest#{SecureRandom.hex(2)}")
    (size - cube_cards.size).times { |i| decklist.entries.create!(card: forest, source: "added", zone: "main", column: 1, position: i) }
  end

  def submit(user: owner)
    described_class.call(draft_participant:, user:)
  end

  it "copies the main deck and sideboard into the submission" do
    build_main_deck(40)

    submission = submit

    expect(submission.entries.where(zone: "main").count).to eq(40)
    expect(submission.entries.where(zone: "main", cube_card_id: nil).count).to eq(37)
    expect(submission.submitted_by).to eq(owner)
  end

  it "replaces the entries when updated" do
    build_main_deck(40)
    submit
    Decklist.find_by(user: owner).entries.find_by(zone: "main", column: 1).destroy!

    expect { expect { submit }.to raise_error(described_class::NotAllowed, /at least 40/) }.not_to change(DeckSubmission, :count)
    expect(DeckSubmission.sole.entries.where(zone: "main").count).to eq(40)

    Decklist.find_by(user: owner).entries.create!(card: Card.last, source: "added", zone: "main", column: 1, position: 99)
    submit

    expect(DeckSubmission.sole.entries.where(zone: "main").count).to eq(40)
  end

  it "needs 40 cards in the main deck" do
    build_main_deck(39)

    expect { submit }.to raise_error(described_class::NotAllowed, /at least 40/)
  end

  it "needs a completed draft" do
    build_main_deck(40)
    draft.update!(status: DraftStatus.active)

    expect { submit }.to raise_error(described_class::NotAllowed, /isn't complete/)
  end

  it "refuses someone who isn't the player of the deck" do
    build_main_deck(40)

    expect { submit(user: create(:user)) }.to raise_error(described_class::NotAllowed, /player of this deck/)
  end

  context "once a tournament exists" do
    let(:tournament) { create(:tournament, draft:) }

    it "still lets a first submission through" do
      build_main_deck(40)
      tournament

      expect { submit }.to change(DeckSubmission, :count).by(1)
    end

    it "locks an existing submission" do
      build_main_deck(40)
      submit
      tournament

      expect { submit }.to raise_error(described_class::NotAllowed, /can't be updated/)
    end

    it "lets only the assigned surrogate submit, not the drafter" do
      surrogate = create(:user)
      create(:tournament_player, tournament:, draft_participant:, surrogate:)
      build_main_deck(40)
      build_main_deck(40, user: surrogate)

      expect { submit }.to raise_error(described_class::NotAllowed, /player of this deck/)
      expect(submit(user: surrogate).submitted_by).to eq(surrogate)
    end
  end
end
