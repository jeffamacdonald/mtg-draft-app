# frozen_string_literal: true

# One round's pairings. When editable, one form reports or corrects every match's result at once.
class TournamentRoundComponent < ViewComponent::Base
  ELIMINATION_TITLES = { 1 => "Final", 2 => "Semifinals", 4 => "Quarterfinals" }.freeze

  def initialize(round:, editable: false, prefix: nil)
    @round = round
    @editable = editable
    @prefix = prefix
  end

  private

  attr_reader :round, :editable

  def title
    [ @prefix, round_name ].compact.join(" ")
  end

  def round_name
    return "Swiss Round #{round.number}" if round.swiss?

    size = round.tournament_matches.size
    ELIMINATION_TITLES.fetch(size, "Round of #{size * 2}")
  end

  def matches
    round.tournament_matches.sort_by { |match| [ match.position || 0, match.created_at ] }
  end

  def name(player)
    label = player.display_name
    player.seed && round.elimination? ? "(#{player.seed}) #{label}" : label
  end

  def result_text(match)
    "#{match.player1_wins}-#{match.player2_wins}#{"-#{match.draws}" if match.draws.positive?}"
  end

  # Results from player 1's side, as "wins-wins-draws" values
  def result_options(match)
    player1 = match.player1.display_name
    player2 = match.player2.display_name
    options = [
      [ "#{player1} wins 2-0", "2-0-0" ], [ "#{player1} wins 2-1", "2-1-0" ], [ "#{player1} wins 1-0", "1-0-0" ]
    ]
    options += [ [ "Draw 1-1", "1-1-0" ], [ "Draw 1-1-1", "1-1-1" ], [ "Draw 0-0", "0-0-0" ] ] if round.swiss?
    options + [ [ "#{player2} wins 1-0", "0-1-0" ], [ "#{player2} wins 2-1", "1-2-0" ], [ "#{player2} wins 2-0", "0-2-0" ] ]
  end

  def selected_result(match)
    "#{match.player1_wins}-#{match.player2_wins}-#{match.draws}" if match.reported?
  end
end
