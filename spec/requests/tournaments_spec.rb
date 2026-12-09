require "rails_helper"

RSpec.describe "Tournaments", type: :request do
  let(:user) { create(:user) }
  let(:draft) { create(:draft, status: DraftStatus.completed) }

  before do
    sign_in user
    create(:draft_participant, draft:, user:)
    create_list(:draft_participant, 3, draft:)
  end

  describe "GET /tournaments" do
    it "lists the user's tournaments and the nav links to the page" do
      tournament = Tournaments::Create.call(draft:, kind: "swiss", swiss_rounds: 2)

      get tournaments_path

      expect(response).to be_successful
      expect(response.body).to include(tournament_path(tournament), "Tournaments")
    end
  end

  describe "GET /tournaments/new" do
    it "shows the create form to a participant of a completed draft" do
      get new_tournament_path(draft_id: draft.id)

      expect(response).to be_successful
      expect(response.body).to include("Create Tournament")
    end

    it "offers the championship option only when the draft is in a league" do
      get new_tournament_path(draft_id: draft.id)
      expect(response.body).not_to include("League championship")

      draft.update!(league: create(:league))
      get new_tournament_path(draft_id: draft.id)
      expect(response.body).to include("League championship")
    end

    it "turns away someone who isn't in the draft" do
      other = create(:draft, status: DraftStatus.completed)

      get new_tournament_path(draft_id: other.id)

      expect(response).to redirect_to(drafts_path)
    end

    it "requires a completed draft" do
      draft.update!(status: DraftStatus.active)

      get new_tournament_path(draft_id: draft.id)

      expect(response).to redirect_to(draft_path(draft))
    end

    it "sends you to the existing tournament" do
      tournament = Tournaments::Create.call(draft:, kind: "swiss", swiss_rounds: 2)

      get new_tournament_path(draft_id: draft.id)

      expect(response).to redirect_to(tournament_path(tournament))
    end
  end

  describe "POST /tournaments" do
    it "creates a Swiss tournament and redirects to it" do
      post tournaments_path(draft_id: draft.id), params: { tournament: { kind: "swiss", swiss_rounds: "2", cut_size: "" } }

      tournament = draft.reload.tournament
      expect(response).to redirect_to(tournament_path(tournament))
      expect(tournament).to be_swiss
      expect(tournament.tournament_rounds.count).to eq(1)
    end

    it "creates the league's championship and completes the league" do
      league = create(:league)
      draft.update!(league:)

      post tournaments_path(draft_id: draft.id), params: { tournament: { kind: "swiss", swiss_rounds: "2", championship: "1" } }

      expect(draft.reload.tournament).to be_championship
      expect(league.reload).to be_completed
    end

    it "shows an error when the league already has a championship" do
      league = create(:league)
      draft.update!(league:)
      other_draft = create(:draft, status: DraftStatus.completed, league:)
      create_list(:draft_participant, 4, draft: other_draft)
      Tournaments::Create.call(draft: other_draft, kind: "swiss", swiss_rounds: 2, championship: true)

      post tournaments_path(draft_id: draft.id), params: { tournament: { kind: "swiss", swiss_rounds: "2", championship: "1" } }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("This league already has a championship")
      expect(draft.reload.tournament).to be_nil
    end

    it "ignores fields that don't apply to the format" do
      post tournaments_path(draft_id: draft.id), params: { tournament: { kind: "single_elimination", swiss_rounds: "9", cut_size: "9" } }

      tournament = draft.reload.tournament
      expect(tournament).to be_single_elimination
      expect([ tournament.swiss_rounds, tournament.cut_size ]).to eq([ nil, nil ])
    end

    it "shows errors in the form when the options are invalid" do
      post tournaments_path(draft_id: draft.id), params: { tournament: { kind: "swiss", swiss_rounds: "3" } }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("can&#39;t exceed 2 for 4 players")
      expect(draft.reload.tournament).to be_nil
    end

    it "does not let a non-participant create one" do
      other = create(:draft, status: DraftStatus.completed)

      post tournaments_path(draft_id: other.id), params: { tournament: { kind: "swiss", swiss_rounds: "1" } }

      expect(other.reload.tournament).to be_nil
    end
  end

  describe "GET /tournaments/:id" do
    let!(:tournament) { Tournaments::Create.call(draft:, kind: "swiss", swiss_rounds: 2) }

    it "shows the current round and standings" do
      get tournament_path(tournament)

      expect(response).to be_successful
      expect(response.body).to include("Swiss Round 1", "Standings")
      expect(response.body.scan("Select result").size).to eq(2)
    end

    it "lists previous rounds once the next is paired" do
      tournament.tournament_rounds.first.tournament_matches.each do |match|
        Tournaments::ReportMatch.call(match:, player1_wins: 2, player2_wins: 0)
      end

      get tournament_path(tournament)

      expect(response.body).to include("Previous rounds", "Swiss Round 2")
    end

    it "turns away someone who isn't in the draft" do
      sign_in create(:user)

      get tournament_path(tournament)

      expect(response).to redirect_to(drafts_path)
    end
  end

  describe "the draft page" do
    it "offers to create a tournament for a completed draft" do
      get draft_path(draft)

      expect(response.body).to include("Create Tournament")
    end

    it "links to the tournament once it exists" do
      tournament = Tournaments::Create.call(draft:, kind: "swiss", swiss_rounds: 2)

      get draft_path(draft)

      expect(response.body).to include(tournament_path(tournament))
      expect(response.body).not_to include("Create Tournament")
    end
  end
end
