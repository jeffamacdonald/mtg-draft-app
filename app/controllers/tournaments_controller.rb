class TournamentsController < ApplicationController
  before_action :set_draft, only: [ :new, :create ]
  before_action :require_creatable, only: [ :new, :create ]
  before_action :set_tournament, only: :show

  def index
  end

  def new
    @tournament = Tournament.new(draft: @draft, kind: "swiss")
    set_swap_options
  end

  def create
    @tournament = Tournaments::Create.call(draft: @draft, swaps: swap_params, **create_params)
    if @tournament.persisted?
      redirect_to tournament_path(@tournament)
    else
      set_swap_options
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

  # Drafters who can be swapped out, and every user not in the draft who can replace them
  def set_swap_options
    @swap_drafters = @draft.draft_participants.order(:display_name)
    @swap_surrogates = User.where.not(id: @draft.draft_participants.select(:user_id)).order(:username)
  end

  def set_tournament
    @tournament = Tournament.includes(:draft, tournament_players: :draft_participant).find(params[:id])
    @participant = tournament_participant?(@tournament)
  end

  # Swiss rounds only apply to swiss and hybrid; the cut only to hybrid
  def create_params
    permitted = params.require(:tournament).permit(:kind, :swiss_rounds, :cut_size, :championship)
    kind = Tournament.kinds.key?(permitted[:kind]) ? permitted[:kind] : "swiss"
    {
      kind:,
      swiss_rounds: (permitted[:swiss_rounds].presence&.to_i unless kind == "single_elimination"),
      cut_size: (permitted[:cut_size].presence&.to_i if kind == "hybrid"),
      championship: ActiveModel::Type::Boolean.new.cast(permitted[:championship]) || false
    }
  end

  # Paired dropdowns post swaps[][draft_participant_id] and swaps[][surrogate_id]; rows without a drafter are ignored
  def swap_params
    rows = params.fetch(:swaps, []).map { |row| row.permit(:draft_participant_id, :surrogate_id) }
    rows.select { |row| row[:draft_participant_id].present? }.to_h { |row| [ row[:draft_participant_id], row[:surrogate_id].presence ] }
  end

  def reject(draft, message)
    flash[:error] = message
    redirect_to draft_path(draft), status: :see_other
  end
end
