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
  # Matches left on "Select result" are skipped.
  def parsed_results
    chosen = params.fetch(:results, {}).permit!.to_h.reject { |_, result| result.blank? }
    raise Tournaments::ReportMatch::InvalidResult, "Choose a result" if chosen.empty?

    matches = @round.tournament_matches.where(id: chosen.keys).index_by { |match| match.id.to_s }
    chosen.to_h do |match_id, result|
      raise Tournaments::ReportMatch::InvalidResult, "Choose a result" unless matches.key?(match_id) && result.match?(RESULT_FORMAT)

      [ matches[match_id], result.split("-").map(&:to_i) ]
    end
  end
end
