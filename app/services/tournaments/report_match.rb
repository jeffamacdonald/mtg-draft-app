# frozen_string_literal: true

module Tournaments
  # Records (or corrects) a best-of-3 result. Once every match in the latest round is reported
  # it pairs the next round, or completes the tournament when there are no more rounds.
  # A result can only be changed while its round is the latest one and the tournament is active.
  class ReportMatch
    class InvalidResult < StandardError; end
    class RoundLocked < StandardError; end

    GAMES_TO_WIN = 2
    MAX_GAMES = 3

    def self.call(match:, player1_wins:, player2_wins:, draws: 0)
      new(match:, player1_wins:, player2_wins:, draws:).call
    end

    def initialize(match:, player1_wins:, player2_wins:, draws:)
      @match = match
      @round = match.tournament_round
      @tournament = @round.tournament
      @player1_wins = player1_wins
      @player2_wins = player2_wins
      @draws = draws
    end

    # The tournament row lock stops two simultaneous reports from both pairing the next round.
    def call
      tournament.with_lock do
        validate!
        match.update!(player1_wins:, player2_wins:, draws:, reported_at: Time.current)
        advance if tournament.active? && round.complete?
      end
      match
    end

    private

    attr_reader :match, :round, :tournament, :player1_wins, :player2_wins, :draws

    def validate!
      raise InvalidResult, "Byes can't be reported" if match.bye?
      raise RoundLocked, "The tournament is completed; results are final" if tournament.completed?
      raise RoundLocked, "Round #{round.number} is no longer the latest round" unless tournament.tournament_rounds.last == round
      raise InvalidResult, "Invalid game scores" unless valid_scores?
      raise InvalidResult, "Elimination matches need a winner" if round.elimination? && player1_wins == player2_wins
    end

    def valid_scores?
      scores = [ player1_wins, player2_wins, draws ]
      return false unless scores.all? { |score| score.is_a?(Integer) && score >= 0 }

      wins = [ player1_wins, player2_wins ]
      wins.all? { |count| count <= GAMES_TO_WIN } && wins.count(GAMES_TO_WIN) < 2 && scores.sum <= MAX_GAMES
    end

    def advance
      return tournament.completed! if tournament.tournament_players.active.count < 2

      if round.swiss?
        advance_from_swiss
      elsif round.tournament_matches.count == 1
        tournament.completed!
      else
        PairEliminationRound.call(tournament:)
      end
    end

    def advance_from_swiss
      if round.number < tournament.swiss_rounds
        PairSwissRound.call(tournament:)
      elsif tournament.hybrid?
        PairEliminationRound.call(tournament:)
      else
        tournament.completed!
      end
    end
  end
end
