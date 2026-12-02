require "rails_helper"

RSpec.describe "Tournament matches", type: :request do
  let(:user) { create(:user) }
  let(:draft) { create(:draft, status: DraftStatus.completed) }
  let!(:tournament) do
    create(:draft_participant, draft:, user:)
    create_list(:draft_participant, 3, draft:)
    Tournaments::Create.call(draft:, kind: "swiss", swiss_rounds: 2)
  end
  let(:match) { tournament.tournament_rounds.first.tournament_matches.first }

  before { sign_in user }

  it "reports the result" do
    patch tournament_match_path(match), params: { result: "2-1-0" }

    expect(response).to redirect_to(tournament_path(tournament))
    expect(match.reload).to be_reported
    expect([ match.player1_wins, match.player2_wins ]).to eq([ 2, 1 ])
  end

  it "asks for a result when none is chosen" do
    patch tournament_match_path(match), params: { result: "" }

    expect(flash[:error]).to eq("Choose a result")
    expect(match.reload).not_to be_reported
  end

  it "shows service errors as a flash message" do
    patch tournament_match_path(match), params: { result: "2-2-0" }

    expect(flash[:error]).to eq("Invalid game scores")
  end

  it "rejects changing a locked round" do
    tournament.tournament_rounds.first.tournament_matches.each do |m|
      Tournaments::ReportMatch.call(match: m, player1_wins: 2, player2_wins: 0)
    end

    patch tournament_match_path(match), params: { result: "0-2-0" }

    expect(flash[:error]).to include("no longer the latest round")
    expect(match.reload.player1_wins).to eq(2)
  end

  it "does not let a non-participant report" do
    sign_in create(:user)

    patch tournament_match_path(match), params: { result: "2-0-0" }

    expect(response).to redirect_to(drafts_path)
    expect(match.reload).not_to be_reported
  end

  it "explains when the next round can't be paired and keeps the round as it was" do
    other = tournament.tournament_rounds.first.tournament_matches.last
    Tournaments::ReportMatch.call(match: other, player1_wins: 2, player2_wins: 0)
    allow(Tournaments::PairSwissRound).to receive(:call).and_raise(Tournaments::PairSwissRound::NoValidPairing)

    patch tournament_match_path(match), params: { result: "2-0-0" }

    expect(response).to redirect_to(tournament_path(tournament))
    expect(flash[:error]).to include("wasn't saved", "rematch")
    expect(match.reload).not_to be_reported
    expect(tournament.tournament_rounds.count).to eq(1)
  end
end
