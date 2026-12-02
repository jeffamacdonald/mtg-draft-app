# frozen_string_literal: true

module Tournaments
  # Drops a player from a tournament during the Swiss stage. They are left out of future Swiss
  # pairings, and an unreported match in the current round is conceded 2-0 to their opponent.
  class DropPlayer
    class NotAllowed < StandardError; end

    def self.call(tournament_player:)
      new(tournament_player:).call
    end

    def initialize(tournament_player:)
      @player = tournament_player
      @tournament = tournament_player.tournament
    end

    def call
      tournament.with_lock do
        round = tournament.tournament_rounds.last
        validate!(round)
        player.update!(dropped: true)
        concede(open_match(round))
      end
      player
    end

    private

    attr_reader :player, :tournament

    def validate!(round)
      raise NotAllowed, "Tournament is over" unless tournament.active?
      raise NotAllowed, "Players can't drop during elimination" if round.elimination?
      raise NotAllowed, "Player has already dropped" if player.dropped?
    end

    def open_match(round)
      round.tournament_matches.where(reported_at: nil).find_by("player1_id = :id OR player2_id = :id", id: player.id)
    end

    def concede(match)
      return unless match

      dropper_is_player1 = match.player1_id == player.id
      ReportMatch.call(match:, player1_wins: dropper_is_player1 ? 0 : 2, player2_wins: dropper_is_player1 ? 2 : 0)
    end
  end
end
