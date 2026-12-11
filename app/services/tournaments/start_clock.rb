module Tournaments
  # Starts (or restarts) the round clock and pushes it to everyone viewing the tournament
  class StartClock
    def self.call(...) = new(...).call

    def initialize(tournament:, minutes:)
      @tournament = tournament
      @minutes = minutes
    end

    def call
      @tournament.update!(round_clock_ends_at: @minutes.minutes.from_now)
      Tournaments::BroadcastClock.call(tournament: @tournament)
    end
  end
end
