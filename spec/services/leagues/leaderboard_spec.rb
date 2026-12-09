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

  def player(tournament, user)
    create(:tournament_player, tournament:, draft_participant: create(:draft_participant, draft: tournament.draft, user:))
  end

  def report(round, player1, player2, player1_wins, player2_wins)
    create(:tournament_match, tournament_round: round, player1:, player2:, player1_wins:, player2_wins:, reported_at: Time.current)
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

  it "breaks match point ties by opponents' match-win %, then game-win %, as in the tournament standings" do
    carol = create(:user)
    dave = create(:user)

    # Bob wins 2-0 against an opponent with no other wins.
    play(create(:draft, league:, status: DraftStatus.completed), bob, dave, 2, 0)

    # Alice wins 2-1, but her opponent (Carol) goes on to win a match, so Alice's opponents' win % is higher.
    tournament = create(:tournament, draft: create(:draft, league:, status: DraftStatus.completed))
    round1 = create(:tournament_round, tournament:, number: 1)
    round2 = create(:tournament_round, tournament:, number: 2)
    alice_player = player(tournament, alice)
    carol_player = player(tournament, carol)
    erin_player = player(tournament, create(:user))
    report(round1, alice_player, carol_player, 2, 1)
    report(round2, carol_player, erin_player, 2, 0)

    rows = described_class.call(league:)

    expect(rows.select { |row| [ alice, bob ].include?(row.user) }.map(&:user)).to eq([ alice, bob ])
  end

  it "leaves the championship out of the results and the draft count" do
    play(create(:draft, league:, status: DraftStatus.completed), alice, bob, 2, 0)
    championship = create(:draft, league:, status: DraftStatus.completed)
    play(championship, bob, alice, 2, 0)
    championship.tournament.update!(championship: true)

    rows = described_class.call(league:)

    expect(rows.find { |row| row.user == alice }).to have_attributes(drafts: 1, match_wins: 1, match_losses: 0)
    expect(rows.find { |row| row.user == bob }).to have_attributes(drafts: 1, match_wins: 0, match_losses: 1)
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

  describe "when the league limits counted drafts" do
    let(:league) { create(:league, counted_drafts: 2) }

    def draft_in_league = create(:draft, league:, status: DraftStatus.completed)

    it "only totals each player's best drafts but still shows every draft they took part in" do
      play(draft_in_league, alice, bob, 2, 0)
      play(draft_in_league, alice, bob, 0, 2)
      play(draft_in_league, alice, bob, 2, 1)

      row = described_class.call(league:).find { |r| r.user == alice }

      expect(row).to have_attributes(drafts: 3, match_wins: 2, match_losses: 0, game_wins: 4, game_losses: 1)
    end

    it "counts every draft when there are fewer than the limit" do
      play(draft_in_league, alice, bob, 0, 2)

      row = described_class.call(league:).find { |r| r.user == alice }

      expect(row).to have_attributes(drafts: 1, match_losses: 1)
    end

    it "counts every draft when the league has no limit" do
      league.update!(counted_drafts: nil)
      3.times { play(draft_in_league, alice, bob, 2, 0) }

      expect(described_class.call(league:).find { |r| r.user == alice }).to have_attributes(match_wins: 3)
    end

    it "ranks drafts by match points, then opponents' match-win %, then game-win %" do
      league.update!(counted_drafts: 1)
      carol = create(:user)
      dave = create(:user)

      # Alice wins 2-0 against an opponent with no other results.
      play(draft_in_league, alice, bob, 2, 0)

      # Alice wins 2-1, but her opponent (Carol) goes on to beat Dave, so her opponent's win % is higher.
      tournament = create(:tournament, draft: draft_in_league)
      round1 = create(:tournament_round, tournament:, number: 1)
      round2 = create(:tournament_round, tournament:, number: 2)
      alice_player = player(tournament, alice)
      carol_player = player(tournament, carol)
      dave_player = player(tournament, dave)
      report(round1, alice_player, carol_player, 2, 1)
      report(round2, carol_player, dave_player, 2, 0)

      row = described_class.call(league:).find { |r| r.user == alice }

      expect(row).to have_attributes(match_wins: 1, game_wins: 2, game_losses: 1)
    end
  end
end
