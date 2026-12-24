# frozen_string_literal: true

module Drafts
  # Removes a participant from a draft that has not started, along with anything they set up before it started.
  class RemoveParticipant
    def self.call(draft_participant:)
      new(draft_participant:).call
    end

    def initialize(draft_participant:)
      @draft_participant = draft_participant
    end

    def call
      ActiveRecord::Base.transaction do
        SurrogateDraftParticipant.where(draft_participant:)
          .or(SurrogateDraftParticipant.where(surrogate_participant: draft_participant))
          .destroy_all
        QueuedPick.where(draft_participant:).destroy_all
        Decklist.where(draft_participant:).destroy_all
        draft_participant.destroy!
      end
    end

    private

    attr_reader :draft_participant
  end
end
