# frozen_string_literal: true

# A single-elimination bracket with one column per round up to the final. Rounds that haven't been
# paired yet show as empty "TBD" matches. View-only; results are reported through the round form.
class TournamentBracketComponent < ViewComponent::Base
  def initialize(rounds:, title: "Bracket")
    @rounds = rounds.select(&:elimination?).sort_by(&:number)
    @title = title
  end

  def render? = rounds.any?

  private

  attr_reader :rounds, :title

  # Each column holds its matches in bracket order (nil where the round isn't paired yet),
  # grouped in pairs that feed the same match in the next round.
  def columns
    first_size = rounds.first.tournament_matches.size
    (0..Math.log2(first_size).to_i).map do |index|
      round = rounds[index]
      matches = round ? round.tournament_matches.sort_by { |match| match.position || 0 } : Array.new(first_size / 2**index)
      { title: round_title(matches.size), pairs: matches.size > 1, groups: matches.size > 1 ? matches.each_slice(2).to_a : [ matches ] }
    end
  end

  def round_title(match_count)
    TournamentRoundComponent::ELIMINATION_TITLES.fetch(match_count, "Round of #{match_count * 2}")
  end

  def player_label(player)
    player.seed ? "(#{player.seed}) #{player.display_name}" : player.display_name
  end

  def wins(match, player_number)
    return unless match.reported?

    player_number == 1 ? match.player1_wins : match.player2_wins
  end
end
