# frozen_string_literal: true

module Tournaments
  # Records the results for several matches of one round at once. All or nothing: if any
  # result is rejected, none are saved.
  class ReportRound
    # results: { match => [ player1_wins, player2_wins, draws ] }
    def self.call(round:, results:)
      new(round:, results:).call
    end

    def initialize(round:, results:)
      @round = round
      @results = results
    end

    # Matches already reported go first so the match that completes the round is reported last;
    # reporting it pairs the next round, which locks this one.
    def call
      ActiveRecord::Base.transaction do
        results.sort_by { |match, _| match.reported? ? 0 : 1 }.each do |match, (player1_wins, player2_wins, draws)|
          ReportMatch.call(match:, player1_wins:, player2_wins:, draws:)
        end
      end
    end

    private

    attr_reader :round, :results
  end
end
