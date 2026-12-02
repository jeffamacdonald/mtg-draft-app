# frozen_string_literal: true

module Tournaments
  # Creates the next single-elimination round. The first round seeds the field (random for
  # single elimination, Swiss standings for hybrid) into a standard bracket, giving first-round
  # byes to the top seeds when the field is not a power of 2. Later rounds pair the previous
  # round's winners in bracket order.
  class PairEliminationRound
    class RoundIncomplete < StandardError; end
    class SwissIncomplete < StandardError; end
    class BracketComplete < StandardError; end

    def self.call(tournament:)
      new(tournament:).call
    end

    def initialize(tournament:)
      @tournament = tournament
    end

    def call
      previous_round = tournament.tournament_rounds.last
      raise RoundIncomplete, "Round #{previous_round.number} has unreported matches" if previous_round && !previous_round.complete?

      pairs = previous_round&.elimination? ? winner_pairs(previous_round) : seeded_pairs(previous_round)

      tournament.transaction do
        round = tournament.tournament_rounds.create!(number: (previous_round&.number || 0) + 1, stage: :elimination)
        pairs.each_with_index { |(player1, player2), position| create_match(round, player1, player2, position) }
        round
      end
    end

    private

    attr_reader :tournament

    def create_match(round, player1, player2, position)
      attributes = { player1:, player2:, position: }
      attributes.merge!(player1_wins: 2, reported_at: Time.current) if player2.nil?
      round.tournament_matches.create!(attributes)
    end

    def winner_pairs(previous_round)
      winners = previous_round.tournament_matches.order(:position).map(&:winner)
      raise BracketComplete, "The final has been played" if winners.size == 1

      winners.each_slice(2).to_a
    end

    def seeded_pairs(previous_round)
      raise SwissIncomplete, "Swiss rounds are not finished" if previous_round && previous_round.number != tournament.swiss_rounds

      players = assign_seeds
      size = 2**Math.log2(players.size).ceil
      bracket_order(size).each_slice(2).map { |high, low| [ players[high - 1], players[low - 1] ] }
    end

    # Players in seed order. Hybrid takes the top of the Swiss standings; otherwise it is random.
    def assign_seeds
      players = if tournament.hybrid?
        Standings.call(tournament:).map(&:player).reject(&:dropped?).first(tournament.cut_size)
      else
        tournament.tournament_players.active.to_a.shuffle
      end
      players.each.with_index(1) { |player, seed| player.update!(seed:) }
    end

    # Seeds in bracket slot order, e.g. 8 => [1, 8, 4, 5, 2, 7, 3, 6] (adjacent slots play).
    # The top seeds can only meet in the final.
    def bracket_order(size)
      order = [ 1 ]
      order = order.flat_map { |seed| [ seed, order.size * 2 + 1 - seed ] } while order.size < size
      order
    end
  end
end
