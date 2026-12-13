# frozen_string_literal: true

module DeckSubmissions
  # The user who may submit a participant's deck: the surrogate the tournament assigned to
  # it, otherwise the drafter.
  class Pilot
    def self.call(draft_participant:)
      new(draft_participant:).call
    end

    def initialize(draft_participant:)
      @draft_participant = draft_participant
    end

    def call
      tournament = draft_participant.draft.tournament
      surrogate_id = tournament&.tournament_players&.find_by(draft_participant:)&.surrogate_id
      surrogate_id || draft_participant.user_id
    end

    private

    attr_reader :draft_participant
  end
end
