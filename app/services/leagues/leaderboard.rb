# frozen_string_literal: true

module Leagues
  # Ranks the drafters of a league by their tournament results across all of its drafts.
  # Results belong to whoever played the deck: the surrogate when there is one, otherwise the drafter.
  # Drafts counts only the drafts a user took part in as a drafter.
  # Only reported matches count; byes are scored as 2-0 wins. Ordered by match points, then game win %.
  class Leaderboard
    Row = Struct.new(:user, :drafts, :match_wins, :match_losses, :match_draws,
                     :game_wins, :game_losses, :game_draws, keyword_init: true) do
      def match_points = match_wins * 3 + match_draws
      def matches_played = match_wins + match_losses + match_draws
      def games_played = game_wins + game_losses + game_draws
      def match_win_rate = matches_played.zero? ? 0.0 : match_wins.to_f / matches_played
      def game_win_rate = games_played.zero? ? 0.0 : game_wins.to_f / games_played
    end

    def self.call(league:)
      new(league:).call
    end

    def initialize(league:)
      @league = league
    end

    def call
      rows = Hash.new { |hash, user| hash[user] = new_row(user) }
      DraftParticipant.where(draft: league.drafts).includes(:user).each { |participant| rows[participant.user].drafts += 1 }

      reported_matches.each do |match|
        record(rows[match.player1.pilot], match.player1_wins, match.player2_wins, match.draws)
        next if match.bye?

        record(rows[match.player2.pilot], match.player2_wins, match.player1_wins, match.draws)
      end

      rows.values.sort_by { |row| [ -row.match_points, -row.game_win_rate, row.user.username.to_s ] }
    end

    private

    attr_reader :league

    def new_row(user)
      Row.new(user:, drafts: 0, match_wins: 0, match_losses: 0, match_draws: 0,
              game_wins: 0, game_losses: 0, game_draws: 0)
    end

    def reported_matches
      TournamentMatch.joins(tournament_round: :tournament)
                     .where(tournaments: { draft_id: league.drafts.select(:id) })
                     .where.not(reported_at: nil)
                     .includes(player1: [ :surrogate, { draft_participant: :user } ], player2: [ :surrogate, { draft_participant: :user } ])
    end

    def record(row, wins, losses, draws)
      return unless row

      if wins > losses then row.match_wins += 1
      elsif wins < losses then row.match_losses += 1
      else row.match_draws += 1
      end
      row.game_wins += wins
      row.game_losses += losses
      row.game_draws += draws
    end
  end
end
