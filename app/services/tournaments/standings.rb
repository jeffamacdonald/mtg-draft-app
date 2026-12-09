# frozen_string_literal: true

module Tournaments
  # Ranks a tournament's players using the official Magic tiebreakers: match points,
  # opponents' match-win %, game-win %, then opponents' game-win %. Only reported matches
  # count. Byes are scored as 2-0 wins and are not treated as opponents. A hybrid tournament's
  # standings cover its Swiss rounds only; the single-elimination stage is shown as a bracket.
  class Standings
    Row = Struct.new(:player, :match_points, :matches_played, :game_points, :games_played,
                     :omw, :gw, :ogw, keyword_init: true)

    WIN_POINTS = 3
    DRAW_POINTS = 1
    MIN_PERCENTAGE = 1.0 / 3

    def self.call(tournament:)
      new(tournament:).call
    end

    def initialize(tournament:)
      @tournament = tournament
    end

    # Rows ordered best to worst. Ties on every tiebreaker keep a stable, arbitrary order.
    def call
      rows = tournament.tournament_players.map { |player| [ player.id, Row.new(player:, match_points: 0, matches_played: 0, game_points: 0, games_played: 0) ] }.to_h
      opponents = Hash.new { |hash, key| hash[key] = [] }

      reported_matches.each { |match| record(match, rows, opponents) }

      rows.each_value do |row|
        row.gw = percentage(row.game_points, row.games_played)
        opponent_rows = rows.values_at(*opponents[row.player.id])
        row.omw = average(opponent_rows) { |opponent| percentage(opponent.match_points, opponent.matches_played) }
        row.ogw = average(opponent_rows) { |opponent| percentage(opponent.game_points, opponent.games_played) }
      end

      rows.values.sort_by { |row| [ -row.match_points, -row.omw, -row.gw, -row.ogw ] }
    end

    private

    attr_reader :tournament

    def reported_matches
      matches = TournamentMatch.joins(:tournament_round)
                               .where(tournament_rounds: { tournament_id: tournament.id })
                               .where.not(reported_at: nil)
      tournament.hybrid? ? matches.where(tournament_rounds: { stage: "swiss" }) : matches
    end

    def record(match, rows, opponents)
      score(rows[match.player1_id], match.player1_wins, match.player2_wins, match.draws)
      return if match.bye?

      score(rows[match.player2_id], match.player2_wins, match.player1_wins, match.draws)
      opponents[match.player1_id] << match.player2_id
      opponents[match.player2_id] << match.player1_id
    end

    def score(row, wins, losses, draws)
      row.matches_played += 1
      row.match_points += wins > losses ? WIN_POINTS : (wins == losses ? DRAW_POINTS : 0)
      row.game_points += wins * WIN_POINTS + draws * DRAW_POINTS
      row.games_played += wins + losses + draws
    end

    # Share of the available points won, never below one third.
    def percentage(points, played)
      return MIN_PERCENTAGE if played.zero?

      [ points.to_f / (played * WIN_POINTS), MIN_PERCENTAGE ].max
    end

    def average(opponent_rows, &block)
      return MIN_PERCENTAGE if opponent_rows.empty?

      opponent_rows.sum(&block) / opponent_rows.size
    end
  end
end
