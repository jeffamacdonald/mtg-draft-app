class TournamentClocksController < ApplicationController
  before_action :set_tournament
  before_action -> { require_tournament_participant(@tournament) }

  MAX_MINUTES = 180

  def create
    minutes = params[:minutes].to_i.clamp(1, MAX_MINUTES)
    Tournaments::StartClock.call(tournament: @tournament, minutes:)
    redirect_to tournament_path(@tournament), status: :see_other
  end

  def destroy
    Tournaments::StopClock.call(tournament: @tournament)
    redirect_to tournament_path(@tournament), status: :see_other
  end

  private

  def set_tournament
    @tournament = Tournament.includes(:draft).find(params[:tournament_id])
  end
end
