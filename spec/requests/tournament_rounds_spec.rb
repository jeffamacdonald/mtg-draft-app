require "rails_helper"

RSpec.describe "Tournament rounds", type: :request do
  let(:user) { create(:user) }
  let(:draft) { create(:draft, status: DraftStatus.completed) }
  let!(:tournament) do
    create(:draft_participant, draft:, user:)
    create_list(:draft_participant, 3, draft:)
    Tournaments::Create.call(draft:, kind: "swiss", swiss_rounds: 2)
  end
  let(:round) { tournament.tournament_rounds.first }
  let(:first_match) { round.tournament_matches.first }
  let(:last_match) { round.tournament_matches.last }

  before { sign_in user }

  def submit(results)
    patch tournament_round_path(round), params: { results: results.transform_keys(&:id) }
  end

  it "reports every chosen result at once and pairs the next round" do
    submit(first_match => "2-1-0", last_match => "0-2-0")

    expect(response).to redirect_to(tournament_path(tournament))
    expect([ first_match.reload.player1_wins, first_match.player2_wins ]).to eq([ 2, 1 ])
    expect(last_match.reload).to be_reported
    expect(tournament.tournament_rounds.count).to eq(2)
  end

  it "saves a partial submission and skips matches left on Select result" do
    patch tournament_round_path(round), params: { results: { first_match.id => "2-0-0", last_match.id => "" } }

    expect(first_match.reload).to be_reported
    expect(last_match.reload).not_to be_reported
  end

  it "corrects an already reported result" do
    Tournaments::ReportMatch.call(match: first_match, player1_wins: 2, player2_wins: 0)

    submit(first_match => "0-2-0", last_match => "2-0-0")

    expect(first_match.reload.player2_wins).to eq(2)
  end

  it "asks for a result when none is chosen" do
    patch tournament_round_path(round), params: { results: { first_match.id => "" } }

    expect(flash[:error]).to eq("Choose a result")
    expect(first_match.reload).not_to be_reported
  end

  it "saves nothing when one result is invalid" do
    submit(first_match => "2-0-0", last_match => "2-2-0")

    expect(flash[:error]).to eq("Invalid game scores")
    expect(first_match.reload).not_to be_reported
  end

  it "rejects changing a locked round" do
    round.tournament_matches.each do |m|
      Tournaments::ReportMatch.call(match: m, player1_wins: 2, player2_wins: 0)
    end

    submit(first_match => "0-2-0")

    expect(flash[:error]).to include("no longer the latest round")
    expect(first_match.reload.player1_wins).to eq(2)
  end

  it "does not let a non-participant report" do
    sign_in create(:user)

    submit(first_match => "2-0-0")

    expect(response).to redirect_to(drafts_path)
    expect(first_match.reload).not_to be_reported
  end

  it "explains when the next round can't be paired and keeps the round as it was" do
    allow(Tournaments::PairSwissRound).to receive(:call).and_raise(Tournaments::PairSwissRound::NoValidPairing)

    submit(first_match => "2-0-0", last_match => "2-0-0")

    expect(flash[:error]).to include("weren't saved", "rematch")
    expect(first_match.reload).not_to be_reported
    expect(tournament.tournament_rounds.count).to eq(1)
  end
end
