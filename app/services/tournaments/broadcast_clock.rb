module Tournaments
  # Replaces the clock on every open tournament page; the same markup for every viewer
  class BroadcastClock
    def self.call(...) = new(...).call

    def initialize(tournament:)
      @tournament = tournament
    end

    def call
      Turbo::StreamsChannel.broadcast_replace_to(
        @tournament, target: ActionView::RecordIdentifier.dom_id(@tournament, :clock),
        content: ApplicationController.render(TournamentClockComponent.new(tournament: @tournament), layout: false)
      )
    end
  end
end
