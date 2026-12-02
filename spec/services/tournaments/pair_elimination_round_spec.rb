require "rails_helper"

RSpec.describe Tournaments::PairEliminationRound do
  let(:tournament) { create(:tournament, kind: "single_elimination", swiss_rounds: nil) }

  def players(count)
    create_list(:tournament_player, count, tournament:)
  end

  def report_all(round)
    round.tournament_matches.where(reported_at: nil).each do |match|
      match.update!(player1_wins: 2, player2_wins: 0, reported_at: Time.current)
    end
  end

  def seed_pairs(round)
    round.tournament_matches.order(:position).map { |m| [ m.player1.seed, m.player2&.seed ] }
  end

  it "seeds an 8 player field 1v8, 4v5, 2v7, 3v6" do
    players(8)
    round = described_class.call(tournament:)

    expect(round).to be_elimination
    expect(seed_pairs(round)).to eq([ [ 1, 8 ], [ 4, 5 ], [ 2, 7 ], [ 3, 6 ] ])
  end

  it "gives the top seeds reported byes when the field is not a power of 2" do
    players(6)
    round = described_class.call(tournament:)
    byes = round.tournament_matches.select(&:bye?)

    expect(seed_pairs(round)).to eq([ [ 1, nil ], [ 4, 5 ], [ 2, nil ], [ 3, 6 ] ])
    expect(byes).to all(be_reported)
  end

  it "pairs winners in bracket order until the final" do
    players(8)
    round1 = described_class.call(tournament:)
    report_all(round1)
    round2 = described_class.call(tournament:)

    expect(seed_pairs(round2)).to eq([ [ 1, 4 ], [ 2, 3 ] ])

    report_all(round2)
    final = described_class.call(tournament:)
    expect(seed_pairs(final)).to eq([ [ 1, 2 ] ])
    expect(final.number).to eq(3)
  end

  it "advances bye winners with the other winners" do
    players(6)
    round1 = described_class.call(tournament:)
    report_all(round1)

    expect(seed_pairs(described_class.call(tournament:))).to eq([ [ 1, 4 ], [ 2, 3 ] ])
  end

  it "raises once the final has been played" do
    players(2)
    report_all(described_class.call(tournament:))

    expect { described_class.call(tournament:) }.to raise_error(described_class::BracketComplete)
  end

  it "refuses to pair while matches are unreported" do
    players(4)
    described_class.call(tournament:)

    expect { described_class.call(tournament:) }.to raise_error(described_class::RoundIncomplete)
  end

  context "when hybrid" do
    let(:tournament) { create(:tournament, kind: "hybrid", swiss_rounds: 1, cut_size: 4) }

    it "cuts the top of the Swiss standings and seeds by rank" do
      all = players(6)
      swiss = Tournaments::PairSwissRound.call(tournament:)
      report_all(swiss)
      winners = swiss.tournament_matches.map(&:player1)

      round = described_class.call(tournament:)

      expect(round.number).to eq(2)
      expect(round.tournament_matches.count).to eq(2)
      expect(all.map { |p| p.reload.seed }.compact.sort).to eq([ 1, 2, 3, 4 ])
      expect(winners.map { |p| p.reload.seed }).to all(be_present)
    end

    it "requires all Swiss rounds to be played first" do
      players(4)
      swiss = Tournaments::PairSwissRound.call(tournament:)
      report_all(swiss)
      tournament.update!(swiss_rounds: 2)

      expect { described_class.call(tournament:) }.to raise_error(described_class::SwissIncomplete)
    end
  end
end
