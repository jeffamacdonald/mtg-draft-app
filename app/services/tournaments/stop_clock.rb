module Tournaments
  # Clears the round clock and removes it from everyone viewing the tournament
  class StopClock
    def self.call(...) = new(...).call

    def initialize(tournament:)
      @tournament = tournament
    end

    def call
      @tournament.update!(round_clock_ends_at: nil)
      Tournaments::BroadcastClock.call(tournament: @tournament)
    end
  end
end
