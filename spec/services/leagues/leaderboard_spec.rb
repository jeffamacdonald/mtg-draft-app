require "rails_helper"

RSpec.describe Leagues::Leaderboard do
  let(:league) { create(:league) }
  let(:alice) { create(:user) }
  let(:bob) { create(:user) }

  def play(draft, p1_user, p2_user, p1_wins, p2_wins)
    tournament = draft.tournament || create(:tournament, draft:)
    round = create(:tournament_round, tournament:, number: tournament.tournament_rounds.count + 1)
    p1 = create(:tournament_player, tournament:, draft_participant: create(:draft_participant, draft:, user: p1_user))
    p2 = create(:tournament_player, tournament:, draft_participant: create(:draft_participant, draft:, user: p2_user))
    create(:tournament_match, tournament_round: round, player1: p1, player2: p2,
           player1_wins: p1_wins, player2_wins: p2_wins, reported_at: Time.current)
  end

  it "totals each drafter's results across the league's drafts and ranks by points" do
    play(create(:draft, league:, status: DraftStatus.completed), alice, bob, 2, 1)
    play(create(:draft, league:, status: DraftStatus.completed), alice, bob, 2, 0)
    play(create(:draft, status: DraftStatus.completed), bob, alice, 2, 0) # outside the league

    rows = described_class.call(league:)

    expect(rows.map(&:user)).to eq([ alice, bob ])
    expect(rows.first).to have_attributes(drafts: 2, match_wins: 2, match_losses: 0, game_wins: 4, game_losses: 1, match_points: 6)
    expect(rows.last).to have_attributes(match_wins: 0, match_losses: 2)
  end

  it "gives a surrogate's results to the surrogate, not the drafter" do
    draft = create(:draft, league:, status: DraftStatus.completed)
    tournament = create(:tournament, draft:)
    round = create(:tournament_round, tournament:, number: 1)
    sub = create(:user)
    p1 = create(:tournament_player, tournament:, surrogate: sub, draft_participant: create(:draft_participant, draft:, user: alice))
    p2 = create(:tournament_player, tournament:, draft_participant: create(:draft_participant, draft:, user: bob))
    create(:tournament_match, tournament_round: round, player1: p1, player2: p2, player1_wins: 2, player2_wins: 0, reported_at: Time.current)

    rows = described_class.call(league:)

    expect(rows.find { |row| row.user == sub }).to have_attributes(match_wins: 1, drafts: 0)
    expect(rows.find { |row| row.user == alice }).to have_attributes(match_wins: 0, drafts: 1)
  end
end
