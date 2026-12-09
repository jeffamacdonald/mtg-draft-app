# frozen_string_literal: true

module Leagues
  # Ranks the drafters of a league by their tournament results across all of its drafts.
  # Results belong to whoever played the deck: the surrogate when there is one, otherwise the drafter.
  # Drafts counts only the drafts a user took part in as a drafter.
  # Only reported matches count; byes are scored as 2-0 wins. The league's championship is left out entirely.
  # Ordered like Tournaments::Standings: match points, opponents' match-win %, game-win %, opponents'
  # game-win %. Each draft's opponent percentages come from that draft's standings and are combined
  # across drafts weighted by the number of opponents faced.
  # When the league sets counted_drafts, only each player's best drafts (ranked the same way)
  # count toward the results; Drafts still shows every draft they took part in.
  class Leaderboard
    MIN_PERCENTAGE = Tournaments::Standings::MIN_PERCENTAGE

    Row = Struct.new(:user, :drafts, :match_wins, :match_losses, :match_draws,
                     :game_wins, :game_losses, :game_draws, :opponents, :omw_total, :ogw_total, keyword_init: true) do
      def match_points = match_wins * 3 + match_draws
      def matches_played = match_wins + match_losses + match_draws
      def games_played = game_wins + game_losses + game_draws
      def match_win_rate = matches_played.zero? ? 0.0 : match_wins.to_f / matches_played
      def game_win_rate = games_played.zero? ? 0.0 : game_wins.to_f / games_played

      # Ranking tiebreakers, computed as in Tournaments::Standings (never below one third).
      def gw = games_played.zero? ? MIN_PERCENTAGE : [ (game_wins * 3 + game_draws).to_f / (games_played * 3), MIN_PERCENTAGE ].max
      def omw = opponents.zero? ? MIN_PERCENTAGE : omw_total / opponents
      def ogw = opponents.zero? ? MIN_PERCENTAGE : ogw_total / opponents
    end

    Standing = Struct.new(:key, :omw, :ogw)

    def self.call(league:)
      new(league:).call
    end

    def initialize(league:)
      @league = league
    end

    def call
      rows = Hash.new { |hash, user| hash[user] = new_row(user) }
      DraftParticipant.where(draft: scoring_drafts).includes(:user).each { |participant| rows[participant.user].drafts += 1 }

      draft_results.group_by { |(user, _draft_id), _result| user }.each do |user, results|
        counted(user, results).each { |(_user, draft_id), result| add(rows[user], result, standings.fetch([ user, draft_id ])) }
      end

      rows.values.sort_by { |row| [ -row.match_points, -row.omw, -row.gw, -row.ogw, row.user.username.to_s ] }
    end

    private

    attr_reader :league

    def scoring_drafts
      league.drafts.where.not(id: Tournament.championships.select(:draft_id))
    end

    def new_row(user)
      Row.new(user:, drafts: 0, match_wins: 0, match_losses: 0, match_draws: 0,
              game_wins: 0, game_losses: 0, game_draws: 0, opponents: 0, omw_total: 0.0, ogw_total: 0.0)
    end

    # One result per player per draft, keyed by [user, draft id].
    def draft_results
      results = Hash.new { |hash, key| hash[key] = new_row(key.first) }
      reported_matches.each do |match|
        draft_id = match.tournament_round.tournament.draft_id
        first = results[[ match.player1.pilot, draft_id ]]
        record(first, match.player1_wins, match.player2_wins, match.draws)
        next if match.bye?

        second = results[[ match.player2.pilot, draft_id ]]
        record(second, match.player2_wins, match.player1_wins, match.draws)
        first.opponents += 1
        second.opponents += 1
      end
      results
    end

    def counted(user, results)
      return results unless league.counted_drafts

      results.sort_by { |(_user, draft_id), _result| standings.fetch([ user, draft_id ]).key }.first(league.counted_drafts)
    end

    # Each player's standing in each draft's tournament, by [user, draft id]; a lower key is better.
    def standings
      @standings ||= scoring_drafts.includes(tournament: { tournament_players: [ :surrogate, { draft_participant: :user } ] })
                           .each_with_object({}) do |draft, standings|
        next unless draft.tournament

        Tournaments::Standings.call(tournament: draft.tournament).group_by { |standing| standing.player.pilot }.each do |pilot, pilot_standings|
          # One user can pilot two decks in a draft: take their better key and average the percentages.
          standings[[ pilot, draft.id ]] = Standing.new(
            pilot_standings.map { |standing| [ -standing.match_points, -standing.omw, -standing.gw, -standing.ogw ] }.min,
            pilot_standings.sum(&:omw) / pilot_standings.size,
            pilot_standings.sum(&:ogw) / pilot_standings.size)
        end
      end
    end

    def add(row, result, standing)
      %i[match_wins match_losses match_draws game_wins game_losses game_draws opponents].each { |stat| row[stat] += result[stat] }
      row.omw_total += standing.omw * result.opponents
      row.ogw_total += standing.ogw * result.opponents
    end

    def reported_matches
      TournamentMatch.joins(tournament_round: :tournament)
                     .where(tournaments: { draft_id: scoring_drafts.select(:id) })
                     .where.not(reported_at: nil)
                     .includes(tournament_round: :tournament,
                               player1: [ :surrogate, { draft_participant: :user } ],
                               player2: [ :surrogate, { draft_participant: :user } ])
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
