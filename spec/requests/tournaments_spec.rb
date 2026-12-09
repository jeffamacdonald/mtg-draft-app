require "rails_helper"

RSpec.describe "Tournaments", type: :request do
  let(:user) { create(:user) }
  let(:draft) { create(:draft, status: DraftStatus.completed) }

  before do
    sign_in user
    create(:draft_participant, draft:, user:)
    create_list(:draft_participant, 3, draft:)
  end

  # Reports every match, round after round, until the tournament completes
  def play_out(tournament)
    until tournament.reload.completed?
      tournament.tournament_rounds.last.tournament_matches.where(reported_at: nil).each do |match|
        Tournaments::ReportMatch.call(match:, player1_wins: 2, player2_wins: 0)
      end
    end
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

  describe "Tournament button on a completed draft" do
    it "is shown to someone outside the draft, without the create option" do
      other = create(:draft, status: DraftStatus.completed)
      get draft_path(other)
      expect(response.body).not_to include("Create Tournament")

      create_list(:draft_participant, 2, draft: other)
      tournament = Tournaments::Create.call(draft: other, kind: "swiss", swiss_rounds: 1)
      get draft_path(other)
      expect(response.body).to include(%(href="#{tournament_path(tournament)}"))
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

    it "lets someone outside the draft view it, without the result form" do
      sign_in create(:user)

      get tournament_path(tournament)

      expect(response).to be_successful
      expect(response.body).to include("Swiss Round 1", "Standings")
      expect(response.body).not_to include("Select result")
    end

    context "when the tournament is hybrid and in its elimination stage" do
      let(:hybrid_draft) { create(:draft, status: DraftStatus.completed) }
      let!(:hybrid) do
        create(:draft_participant, draft: hybrid_draft, user:)
        create_list(:draft_participant, 3, draft: hybrid_draft)
        Tournaments::Create.call(draft: hybrid_draft, kind: "hybrid", swiss_rounds: 1, cut_size: 4).tap do |tournament|
          tournament.tournament_rounds.first.tournament_matches.each do |match|
            Tournaments::ReportMatch.call(match:, player1_wins: 2, player2_wins: 0)
          end
        end
      end

      it "shows the bracket above the Swiss standings, and the Swiss round with the other rounds" do
        get tournament_path(hybrid)

        expect(response.body).to include("Bracket", "Semifinals", "Previous rounds", "Swiss Round 1")
        expect(response.body.index("Bracket")).to be < response.body.index("Standings")
      end

      it "keeps the current round's form while the tournament is in progress" do
        get tournament_path(hybrid)

        expect(response.body).to include("Select result")
      end

      it "doesn't repeat a finished tournament's last round as its own card" do
        play_out(hybrid)

        get tournament_path(hybrid)

        expect(response.body).to include("bracket-round", "Completed", "Swiss Round 1")
        expect(response.body).not_to match(/card-header">\s*Final/)
      end

      it "leaves the elimination rounds out of the previous rounds" do
        get tournament_path(hybrid)

        previous = response.body[response.body.index("Previous rounds")..]
        expect(previous).not_to include("Semifinals")
      end
    end

    context "when the tournament is finished" do
      def finished_tournament(kind)
        other_draft = create(:draft, status: DraftStatus.completed)
        create(:draft_participant, draft: other_draft, user:)
        create_list(:draft_participant, 3, draft: other_draft)
        options = kind == "swiss" ? { swiss_rounds: 2 } : {}
        Tournaments::Create.call(draft: other_draft, kind:, **options).tap { |tournament| play_out(tournament) }
      end

      it "lists every Swiss round, with no separate results form for the last one" do
        get tournament_path(finished_tournament("swiss"))

        expect(response.body).to include("Completed", "Swiss Round 1", "Swiss Round 2")
        expect(response.body).not_to include("Previous rounds", "Select result")
      end

      it "shows a single elimination tournament as a bracket with no round cards" do
        get tournament_path(finished_tournament("single_elimination"))

        expect(response.body).to include("bracket-round", "Semifinals", "Completed")
        expect(response.body).not_to include("Select result", "Rounds")
        expect(response.body).not_to match(/card-header">\s*(Final|Semifinals)/)
      end
    end

    it "shows an unfinished single elimination tournament's bracket along with the results form" do
      other_draft = create(:draft, status: DraftStatus.completed)
      create(:draft_participant, draft: other_draft, user:)
      create_list(:draft_participant, 3, draft: other_draft)
      single = Tournaments::Create.call(draft: other_draft, kind: "single_elimination")

      get tournament_path(single)

      expect(response.body).to include("bracket-round", "Select result")
    end

    it "shows no bracket for a Swiss tournament" do
      get tournament_path(tournament)

      expect(response.body).not_to include("bracket-round")
    end

    it "lists previous rounds once the next is paired" do
      tournament.tournament_rounds.first.tournament_matches.each do |match|
        Tournaments::ReportMatch.call(match:, player1_wins: 2, player2_wins: 0)
      end

      get tournament_path(tournament)

      expect(response.body).to include("Previous rounds", "Swiss Round 2")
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
