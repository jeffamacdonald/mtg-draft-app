require "rails_helper"

RSpec.describe "Tournament clocks", type: :request do
  let(:user) { create(:user) }
  let(:draft) { create(:draft, status: DraftStatus.completed) }
  let!(:tournament) do
    create(:draft_participant, draft:, user:)
    create_list(:draft_participant, 3, draft:)
    Tournaments::Create.call(draft:, kind: "swiss", swiss_rounds: 2)
  end

  before { sign_in user }

  it "starts the clock for the given minutes and shows it on the page" do
    post tournament_clock_path(tournament), params: { minutes: 50 }

    expect(response).to redirect_to(tournament_path(tournament))
    expect(tournament.reload.round_clock_ends_at).to be_within(5.seconds).of(50.minutes.from_now)
    get tournament_path(tournament)
    expect(response.body).to include('data-controller="round-clock"')
  end

  it "stops the clock" do
    tournament.update!(round_clock_ends_at: 10.minutes.from_now)

    delete tournament_clock_path(tournament)

    expect(tournament.reload.round_clock_ends_at).to be_nil
  end

  it "rejects users outside the draft" do
    sign_in create(:user)

    post tournament_clock_path(tournament), params: { minutes: 50 }

    expect(tournament.reload.round_clock_ends_at).to be_nil
  end
end
