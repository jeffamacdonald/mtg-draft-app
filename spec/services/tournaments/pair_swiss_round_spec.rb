require "rails_helper"

RSpec.describe Tournaments::PairSwissRound do
  let(:tournament) { create(:tournament) }

  def players(count)
    create_list(:tournament_player, count, tournament:)
  end

  def report_all(round, winner: :player1)
    round.tournament_matches.where(reported_at: nil).each do |match|
      match.update!(player1_wins: winner == :player1 ? 2 : 0, player2_wins: winner == :player1 ? 0 : 2, reported_at: Time.current)
    end
  end

  def pairs_of(round)
    round.tournament_matches.reload.reject(&:bye?).map { |match| [ match.player1_id, match.player2_id ].to_set }
  end

  it "pairs every player in round 1" do
    players(4)
    round = described_class.call(tournament:)

    expect(round.number).to eq(1)
    expect(round).to be_swiss
    expect(round.tournament_matches.count).to eq(2)
    expect(round.tournament_matches.flat_map { |m| [ m.player1_id, m.player2_id ] }.uniq.size).to eq(4)
  end

  it "gives a reported 2-0 bye to one player when the count is odd" do
    players(5)
    round = described_class.call(tournament:)
    bye = round.tournament_matches.find(&:bye?)

    expect(round.tournament_matches.count).to eq(3)
    expect(bye).to be_reported
    expect(bye.player1_wins).to eq(2)
  end

  it "refuses to pair while the previous round has unreported matches" do
    players(4)
    described_class.call(tournament:)

    expect { described_class.call(tournament:) }.to raise_error(described_class::RoundIncomplete)
  end

  it "pairs winners with winners and losers with losers in round 2" do
    players(4)
    round1 = described_class.call(tournament:)
    report_all(round1)
    winners = round1.tournament_matches.map(&:player1_id).to_set
    losers = round1.tournament_matches.map(&:player2_id).to_set

    round2 = described_class.call(tournament:)

    expect(pairs_of(round2)).to contain_exactly(winners, losers)
  end

  it "never repeats an opponent" do
    players(8)
    played = Set.new
    4.times do
      round = described_class.call(tournament:)
      pairs_of(round).each do |pair|
        expect(played).not_to include(pair)
        played << pair
      end
      report_all(round)
    end
  end

  it "does not give a second bye to the same player" do
    players(5)
    bye_players = []
    3.times do
      round = described_class.call(tournament:)
      bye_players << round.tournament_matches.find(&:bye?).player1_id
      report_all(round)
    end

    expect(bye_players.uniq).to eq(bye_players)
  end

  it "excludes dropped players" do
    all = players(5)
    all.last.update!(dropped: true)
    round = described_class.call(tournament:)

    expect(round.tournament_matches.flat_map { |m| [ m.player1_id, m.player2_id ] }).not_to include(all.last.id)
  end

  it "raises when no rematch-free pairing exists" do
    two = players(2)
    round1 = described_class.call(tournament:)
    report_all(round1)

    expect { described_class.call(tournament:) }.to raise_error(described_class::NoValidPairing)
    expect(two.size).to eq(2)
  end
end
