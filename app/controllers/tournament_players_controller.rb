class TournamentPlayersController < ApplicationController
  before_action :set_player
  before_action -> { require_draft_participant(@tournament.draft) }

  def drop
    Tournaments::DropPlayer.call(tournament_player: @player)
    flash[:success] = "#{@player.draft_participant.display_name} dropped."
    redirect_to tournament_path(@tournament), status: :see_other
  rescue Tournaments::DropPlayer::NotAllowed => error
    flash[:error] = error.message
    redirect_to tournament_path(@tournament), status: :see_other
  rescue Tournaments::PairSwissRound::NoValidPairing
    flash[:error] = "#{@player.draft_participant.display_name} wasn't dropped: the next round can't be paired " \
                    "without a rematch once their match is conceded."
    redirect_to tournament_path(@tournament), status: :see_other
  end

  private

  def set_player
    @player = TournamentPlayer.includes(:tournament, :draft_participant).find(params[:id])
    @tournament = @player.tournament
  end
end
