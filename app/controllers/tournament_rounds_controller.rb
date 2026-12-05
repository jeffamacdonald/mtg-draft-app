class TournamentRoundsController < ApplicationController
  before_action :set_round
  before_action -> { require_tournament_participant(@tournament) }

  RESULT_FORMAT = /\A\d-\d-\d\z/

  def update
    Tournaments::ReportRound.call(round: @round, results: parsed_results)
    flash[:success] = "Results saved."
    redirect_to tournament_path(@tournament), status: :see_other
  rescue Tournaments::ReportMatch::InvalidResult, Tournaments::ReportMatch::RoundLocked => error
    flash[:error] = error.message
    redirect_to tournament_path(@tournament), status: :see_other
  rescue Tournaments::PairSwissRound::NoValidPairing
    flash[:error] = "These results weren't saved: the next round can't be paired without a rematch. " \
                    "This usually happens after players drop."
    redirect_to tournament_path(@tournament), status: :see_other
  end

  private

  def set_round
    @round = TournamentRound.find(params[:id])
    @tournament = @round.tournament
  end

  # The form posts results[match id] = "player1 wins-player2 wins-drawn games", e.g. "2-1-0".
  # Every match (byes excepted) needs a result.
  def parsed_results
    submitted = params.fetch(:results, {}).permit!.to_h
    @round.tournament_matches.reject(&:bye?).to_h do |match|
      result = submitted[match.id.to_s].to_s
      raise Tournaments::ReportMatch::InvalidResult, "Choose a result for every match" unless result.match?(RESULT_FORMAT)

      [ match, result.split("-").map(&:to_i) ]
    end
  end
end
