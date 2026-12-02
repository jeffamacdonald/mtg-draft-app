# frozen_string_literal: true

module Tournaments
  # Creates the next Swiss round. Round 1 is random. Later rounds pair players with the same
  # match points (randomly within a group), pairing down when a group is odd. Players never
  # replay an opponent, and a bye goes to the lowest-ranked player who has not had one.
  class PairSwissRound
    class RoundIncomplete < StandardError; end
    class NoValidPairing < StandardError; end

    def self.call(tournament:)
      new(tournament:).call
    end

    def initialize(tournament:)
      @tournament = tournament
    end

    def call
      previous_round = tournament.tournament_rounds.last
      raise RoundIncomplete, "Round #{previous_round.number} has unreported matches" if previous_round && !previous_round.complete?

      standings = Standings.call(tournament:)
      @played = previous_opponents
      pairs, bye_player = find_pairing(standings)

      tournament.transaction do
        round = tournament.tournament_rounds.create!(number: (previous_round&.number || 0) + 1, stage: :swiss)
        pairs.each { |player1, player2| round.tournament_matches.create!(player1:, player2:) }
        if bye_player
          round.tournament_matches.create!(player1: bye_player, player1_wins: 2, reported_at: Time.current)
        end
        round
      end
    end

    private

    attr_reader :tournament

    # Players keyed by id => ids they have already faced
    def previous_opponents
      played = Hash.new { |hash, key| hash[key] = Set.new }
      tournament_matches.each do |match|
        next if match.bye?

        played[match.player1_id] << match.player2_id
        played[match.player2_id] << match.player1_id
      end
      played
    end

    def tournament_matches
      TournamentMatch.joins(:tournament_round).where(tournament_rounds: { tournament_id: tournament.id })
    end

    def byes_given
      tournament_matches.where(player2_id: nil).pluck(:player1_id).to_set
    end

    # Returns [pairs, bye_player]. Players are ordered by points, shuffled within a points group.
    def find_pairing(standings)
      active = standings.reject { |row| row.player.dropped? }
      ordered = active.group_by(&:match_points).sort_by { |points, _| -points }.flat_map { |_, rows| rows.shuffle }.map(&:player)
      if ordered.size.even?
        pairs = pair_up(ordered)
        return [ pairs, nil ] if pairs
      end

      byes = byes_given
      bye_candidates = active.reverse.map(&:player).reject { |player| byes.include?(player.id) }
      bye_candidates.each do |bye_player|
        pairs = pair_up(ordered - [ bye_player ])
        return [ pairs, bye_player ] if pairs
      end

      raise NoValidPairing, "Could not pair round without rematches"
    end

    # Backtracking: the top unpaired player takes the next-best opponent they haven't played.
    # Returns nil when no rematch-free pairing exists.
    def pair_up(players)
      return [] if players.empty?

      first, *rest = players
      rest.each_with_index do |opponent, index|
        next if @played[first.id].include?(opponent.id)

        remaining = pair_up(rest[0...index] + rest[(index + 1)..])
        return [ [ first, opponent ] ] + remaining if remaining
      end
      nil
    end
  end
end
