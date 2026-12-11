# frozen_string_literal: true

# The big round clock shown at the top of the tournament page; renders only its (replaceable) wrapper when no clock is running.
class TournamentClockComponent < ViewComponent::Base
  def initialize(tournament:)
    @tournament = tournament
  end

  private

  attr_reader :tournament

  def running?
    tournament.round_clock_ends_at.present?
  end

  def seconds_remaining
    [ (tournament.round_clock_ends_at - Time.current).ceil, 0 ].max
  end
end
