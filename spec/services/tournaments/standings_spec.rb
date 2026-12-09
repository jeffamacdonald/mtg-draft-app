require "rails_helper"

RSpec.describe Tournaments::Standings do
  let(:tournament) { create(:tournament) }
  let(:round) { create(:tournament_round, tournament:, number: 1) }
  let(:a) { create(:tournament_player, tournament:) }
  let(:b) { create(:tournament_player, tournament:) }
  let(:c) { create(:tournament_player, tournament:) }

  def report(player1, player2, p1_wins, p2_wins, draws = 0)
    create(:tournament_match, tournament_round: round, player1:, player2:,
           player1_wins: p1_wins, player2_wins: p2_wins, draws:, reported_at: Time.current)
  end

  def row_for(rows, player)
    rows.find { |row| row.player == player }
  end

  it "awards 3 points for a win, 1 for a draw and 0 for a loss" do
    report(a, b, 2, 1)
    rows = described_class.call(tournament:)

    expect(row_for(rows, a).match_points).to eq(3)
    expect(row_for(rows, b).match_points).to eq(0)
    expect(rows.first.player).to eq(a)
  end

  it "counts only the Swiss rounds in a hybrid tournament's standings" do
    hybrid = create(:tournament, kind: "hybrid", cut_size: 2)
    x = create(:tournament_player, tournament: hybrid)
    y = create(:tournament_player, tournament: hybrid)
    swiss_round = create(:tournament_round, tournament: hybrid, number: 1)
    cut_round = create(:tournament_round, tournament: hybrid, number: 2, stage: "elimination")
    create(:tournament_match, tournament_round: swiss_round, player1: x, player2: y, player1_wins: 2, player2_wins: 0, reported_at: Time.current)
    create(:tournament_match, tournament_round: cut_round, player1: x, player2: y, player1_wins: 0, player2_wins: 2, reported_at: Time.current)

    rows = described_class.call(tournament: hybrid)

    expect(row_for(rows, x)).to have_attributes(match_points: 3, matches_played: 1)
    expect(row_for(rows, y)).to have_attributes(match_points: 0, matches_played: 1)
  end

  it "scores a drawn match as 1 point each" do
    report(a, b, 1, 1, 1)
    rows = described_class.call(tournament:)

    expect(rows.map(&:match_points)).to eq([ 1, 1 ])
  end

  it "ignores unreported matches" do
    create(:tournament_match, tournament_round: round, player1: a, player2: b)

    expect(described_class.call(tournament:).map(&:match_points)).to all(eq(0))
  end

  it "scores a bye as a 2-0 win and does not count the bye as an opponent" do
    create(:tournament_match, tournament_round: round, player1: a, player2: nil,
           player1_wins: 2, reported_at: Time.current)
    row = row_for(described_class.call(tournament:), a)

    expect(row.match_points).to eq(3)
    expect(row.gw).to eq(1.0)
    expect(row.omw).to eq(Tournaments::Standings::MIN_PERCENTAGE)
  end

  it "floors percentages at one third" do
    report(a, b, 2, 0)
    loser = row_for(described_class.call(tournament:), b)

    expect(loser.gw).to eq(Tournaments::Standings::MIN_PERCENTAGE)
  end

  it "breaks match point ties by opponents' match-win percentage" do
    d = create(:tournament_player, tournament:)
    report(a, c, 2, 0)  # a beats c
    report(b, d, 2, 0)  # b beats d
    report(c, d, 2, 0)  # c beats d, so a's opponent (c) has points and b's opponent (d) has none

    rows = described_class.call(tournament:)

    expect(row_for(rows, a).omw).to be > row_for(rows, b).omw
    expect(rows.index(row_for(rows, a))).to be < rows.index(row_for(rows, b))
  end
end
