# frozen_string_literal: true

module Decklists
  # Cards in a participant's pick queue that nobody has picked yet. The queue is private,
  # so only the participant's own user gets any.
  class QueuedCards
    def self.call(draft_participant:, user:)
      new(draft_participant:, user:).call
    end

    def initialize(draft_participant:, user:)
      @draft_participant = draft_participant
      @user = user
    end

    def call
      return CubeCard.none unless draft_participant.user_id == user.id

      picked_ids = ParticipantPick.where(draft_id: draft_participant.draft_id).where.not(cube_card_id: nil).select(:cube_card_id)
      CubeCard.where(id: draft_participant.queued_picks.select(:cube_card_id)).where.not(id: picked_ids)
    end

    private

    attr_reader :draft_participant, :user
  end
end
