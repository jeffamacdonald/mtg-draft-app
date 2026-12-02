class TournamentMatchesController < ApplicationController
  before_action :set_match
  before_action -> { require_draft_participant(@tournament.draft) }

  RESULT_FORMAT = /\A\d-\d-\d\z/

  def update
    player1_wins, player2_wins, draws = parsed_result
    Tournaments::ReportMatch.call(match: @match, player1_wins:, player2_wins:, draws:)
    flash[:success] = "Result saved."
    redirect_to tournament_path(@tournament), status: :see_other
  rescue Tournaments::ReportMatch::InvalidResult, Tournaments::ReportMatch::RoundLocked => error
    flash[:error] = error.message
    redirect_to tournament_path(@tournament), status: :see_other
  rescue Tournaments::PairSwissRound::NoValidPairing
    flash[:error] = "This result wasn't saved: the next round can't be paired without a rematch. " \
                    "This usually happens after players drop."
    redirect_to tournament_path(@tournament), status: :see_other
  end

  private

  def set_match
    @match = TournamentMatch.find(params[:id])
    @tournament = @match.tournament_round.tournament
  end

  # The result select posts "player1 wins-player2 wins-drawn games", e.g. "2-1-0"
  def parsed_result
    result = params[:result].to_s
    raise Tournaments::ReportMatch::InvalidResult, "Choose a result" unless result.match?(RESULT_FORMAT)

    result.split("-").map(&:to_i)
  end
end
