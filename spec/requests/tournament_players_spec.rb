require "rails_helper"

RSpec.describe "Tournament players", type: :request do
  let(:user) { create(:user) }
  let(:draft) { create(:draft, status: DraftStatus.completed) }
  let!(:tournament) do
    create(:draft_participant, draft:, user:)
    create_list(:draft_participant, 3, draft:)
    Tournaments::Create.call(draft:, kind: "swiss", swiss_rounds: 2)
  end
  let(:match) { tournament.tournament_rounds.first.tournament_matches.first }

  before { sign_in user }

  it "drops the player and concedes their open match" do
    post drop_tournament_player_path(match.player1)

    expect(response).to redirect_to(tournament_path(tournament))
    expect(match.player1.reload).to be_dropped
    expect(match.reload.player2_wins).to eq(2)
  end

  it "shows service errors as a flash message" do
    match.player1.update!(dropped: true)

    post drop_tournament_player_path(match.player1)

    expect(flash[:error]).to eq("Player has already dropped")
  end

  it "does not let a non-participant drop anyone" do
    sign_in create(:user)

    post drop_tournament_player_path(match.player1)

    expect(response).to redirect_to(drafts_path)
    expect(match.player1.reload).not_to be_dropped
  end

  it "explains when the next round can't be paired and leaves the player in" do
    other = tournament.tournament_rounds.first.tournament_matches.last
    Tournaments::ReportMatch.call(match: other, player1_wins: 2, player2_wins: 0)
    allow(Tournaments::PairSwissRound).to receive(:call).and_raise(Tournaments::PairSwissRound::NoValidPairing)

    post drop_tournament_player_path(match.player1)

    expect(response).to redirect_to(tournament_path(tournament))
    expect(flash[:error]).to include("wasn't dropped", "rematch")
    expect(match.player1.reload).not_to be_dropped
    expect(match.reload).not_to be_reported
  end
end
