require "rails_helper"

RSpec.describe Tournaments::DropPlayer do
  let(:draft) { create(:draft, status: DraftStatus.completed) }
  let(:players) { 4 }
  let(:options) { { kind: "swiss", swiss_rounds: 2 } }
  let(:tournament) do
    create_list(:draft_participant, players, draft:)
    Tournaments::Create.call(draft:, **options)
  end
  let(:round1) { tournament.tournament_rounds.first }

  def report_round(round)
    round.tournament_matches.reject(&:reported?).each do |match|
      Tournaments::ReportMatch.call(match:, player1_wins: 2, player2_wins: 0)
    end
  end

  it "marks the player dropped" do
    player = round1.tournament_matches.first.player1
    described_class.call(tournament_player: player)

    expect(player.reload).to be_dropped
  end

  it "concedes the player's unreported match 2-0 to their opponent" do
    match = round1.tournament_matches.first
    described_class.call(tournament_player: match.player1)

    expect(match.reload).to be_reported
    expect([ match.player1_wins, match.player2_wins ]).to eq([ 0, 2 ])
  end

  it "concedes correctly when the dropper is player 2" do
    match = round1.tournament_matches.first
    described_class.call(tournament_player: match.player2)

    expect([ match.reload.player1_wins, match.player2_wins ]).to eq([ 2, 0 ])
  end

  it "pairs the next round without the dropped player when it completes the round" do
    first, second = round1.tournament_matches.to_a
    Tournaments::ReportMatch.call(match: first, player1_wins: 2, player2_wins: 0)
    dropper = second.player1
    described_class.call(tournament_player: dropper)

    round2 = tournament.tournament_rounds.last
    expect(round2.number).to eq(2)
    expect(round2.tournament_matches.flat_map { |m| [ m.player1_id, m.player2_id ] }).not_to include(dropper.id)
  end

  it "leaves a bye match alone" do
    create_list(:draft_participant, 3, draft:)
    round = Tournaments::Create.call(draft:, kind: "swiss", swiss_rounds: 1).tournament_rounds.first
    bye = round.tournament_matches.find(&:bye?)
    described_class.call(tournament_player: bye.player1)

    expect(bye.reload.player1_wins).to eq(2)
    expect(bye.player1.reload).to be_dropped
  end

  it "ends the tournament when fewer than 2 players remain" do
    first, second = round1.tournament_matches.to_a
    Tournaments::ReportMatch.call(match: first, player1_wins: 2, player2_wins: 0)
    described_class.call(tournament_player: first.player1)
    described_class.call(tournament_player: first.player2)
    described_class.call(tournament_player: second.player1)

    expect(tournament.reload).to be_completed
  end

  it "rejects dropping twice" do
    player = round1.tournament_matches.first.player1
    described_class.call(tournament_player: player)

    expect { described_class.call(tournament_player: player) }.to raise_error(described_class::NotAllowed)
  end

  it "rejects dropping from a completed tournament" do
    report_round(round1)
    report_round(tournament.tournament_rounds.last)

    expect { described_class.call(tournament_player: round1.tournament_matches.first.player1) }
      .to raise_error(described_class::NotAllowed)
  end

  context "when single elimination" do
    let(:options) { { kind: "single_elimination" } }

    it "rejects dropping during elimination" do
      expect { described_class.call(tournament_player: round1.tournament_matches.first.player1) }
        .to raise_error(described_class::NotAllowed)
    end
  end
end
