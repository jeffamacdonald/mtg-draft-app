class TournamentsController < ApplicationController
  before_action :set_draft, only: [ :new, :create ]
  before_action :require_creatable, only: [ :new, :create ]
  before_action :set_tournament, only: :show

  def index
  end

  def new
    @tournament = Tournament.new(draft: @draft, kind: "swiss")
  end

  def create
    @tournament = Tournaments::Create.call(draft: @draft, **create_params)
    if @tournament.persisted?
      redirect_to tournament_path(@tournament)
    else
      render :new, status: :unprocessable_entity
    end
  end

  def show
    @rounds = @tournament.tournament_rounds.includes(tournament_matches: [ { player1: :draft_participant }, { player2: :draft_participant } ]).to_a
    @standings = Tournaments::Standings.call(tournament: @tournament) unless @tournament.single_elimination?
  end

  private

  def set_draft
    @draft = Draft.find(params[:draft_id])
  end

  def require_creatable
    require_draft_participant(@draft)
    return if performed?
    return reject(@draft, "A tournament needs a completed draft.") unless @draft.completed?

    redirect_to(tournament_path(@draft.tournament), status: :see_other) if @draft.tournament
  end

  def set_tournament
    @tournament = Tournament.includes(:draft, tournament_players: :draft_participant).find(params[:id])
    require_draft_participant(@tournament.draft)
  end

  # Swiss rounds only apply to swiss and hybrid; the cut only to hybrid
  def create_params
    permitted = params.require(:tournament).permit(:kind, :swiss_rounds, :cut_size)
    kind = Tournament.kinds.key?(permitted[:kind]) ? permitted[:kind] : "swiss"
    {
      kind:,
      swiss_rounds: (permitted[:swiss_rounds].presence&.to_i unless kind == "single_elimination"),
      cut_size: (permitted[:cut_size].presence&.to_i if kind == "hybrid")
    }
  end

  def reject(draft, message)
    flash[:error] = message
    redirect_to draft_path(draft), status: :see_other
  end
end
