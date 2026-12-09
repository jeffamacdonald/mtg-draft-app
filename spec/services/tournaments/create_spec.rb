require "rails_helper"

RSpec.describe Tournaments::Create do
  let(:draft) { create(:draft, status: DraftStatus.completed) }

  before { create_list(:draft_participant, 4, draft:) }

  def create_tournament(**options)
    described_class.call(draft:, kind: "swiss", swiss_rounds: 2, **options)
  end

  it "creates the tournament, enrolls every participant, and pairs round 1" do
    tournament = create_tournament

    expect(tournament).to be_persisted
    expect(tournament).to be_active
    expect(tournament.tournament_players.count).to eq(4)
    expect(tournament.tournament_rounds.count).to eq(1)
    expect(tournament.tournament_rounds.first).to be_swiss
  end

  describe "championship" do
    let(:league) { create(:league) }
    let(:draft) { create(:draft, status: DraftStatus.completed, league:) }

    it "marks the tournament as the league's championship and completes the league" do
      tournament = create_tournament(championship: true)

      expect(tournament).to be_persisted
      expect(tournament).to be_championship
      expect(league.reload).to be_completed
    end

    it "leaves the league active for an ordinary tournament" do
      create_tournament

      expect(league.reload).to be_active
    end

    it "rejects a second championship in the same league" do
      create_tournament(championship: true)
      other_draft = create(:draft, status: DraftStatus.completed, league:)
      create_list(:draft_participant, 4, draft: other_draft)

      tournament = described_class.call(draft: other_draft, kind: "swiss", swiss_rounds: 2, championship: true)

      expect(tournament).not_to be_persisted
      expect(tournament.errors.full_messages).to include("This league already has a championship")
    end

    it "rejects a championship for a draft that is not in a league" do
      draft.update!(league: nil)

      tournament = create_tournament(championship: true)

      expect(tournament).not_to be_persisted
      expect(tournament.errors.full_messages).to include("A championship needs a draft in a league")
    end
  end

  describe "surrogates" do
    let(:missing) { draft.draft_participants.first }
    let(:dropped_out) { draft.draft_participants.second }
    let(:surrogate) { create(:user) }

    it "assigns a surrogate to a swapped drafter and drops a drafter with no replacement" do
      tournament = create_tournament(swiss_rounds: 1, swaps: { missing.id => surrogate.id, dropped_out.id => nil })

      expect(tournament).to be_persisted
      expect(tournament.tournament_players.find_by(draft_participant: missing).surrogate).to eq(surrogate)
      expect(tournament.tournament_players.find_by(draft_participant: dropped_out)).to be_dropped
      expect(tournament.tournament_rounds.first.tournament_matches.flat_map { |m| [ m.player1, m.player2 ] }.compact)
        .not_to include(tournament.tournament_players.find_by(draft_participant: dropped_out))
    end

    it "rejects a surrogate who is already in the draft" do
      tournament = create_tournament(swaps: { missing.id => dropped_out.user_id })

      expect(tournament).not_to be_persisted
    end

    it "rejects the same surrogate twice" do
      tournament = create_tournament(swaps: { missing.id => surrogate.id, dropped_out.id => surrogate.id })

      expect(tournament).not_to be_persisted
    end
  end

  it "pairs a seeded elimination round 1 for single elimination" do
    tournament = described_class.call(draft:, kind: "single_elimination")

    expect(tournament.tournament_rounds.first).to be_elimination
    expect(tournament.tournament_players.pluck(:seed)).to match_array([ 1, 2, 3, 4 ])
  end

  it "starts hybrid tournaments with a Swiss round" do
    tournament = described_class.call(draft:, kind: "hybrid", swiss_rounds: 2, cut_size: 4)

    expect(tournament).to be_persisted
    expect(tournament.tournament_rounds.first).to be_swiss
  end

  it "rejects a draft that is not completed" do
    draft.update!(status: DraftStatus.active)

    expect(create_tournament).not_to be_persisted
    expect(Tournament.count).to eq(0)
  end

  it "rejects more Swiss rounds than half the players" do
    tournament = create_tournament(swiss_rounds: 3)

    expect(tournament).not_to be_persisted
    expect(tournament.errors[:swiss_rounds]).to be_present
  end

  it "rejects a cut larger than the field" do
    tournament = described_class.call(draft:, kind: "hybrid", swiss_rounds: 2, cut_size: 8)

    expect(tournament.errors[:cut_size]).to be_present
  end

  it "rejects a second tournament for the same draft" do
    create_tournament

    expect(create_tournament).not_to be_persisted
  end
end
