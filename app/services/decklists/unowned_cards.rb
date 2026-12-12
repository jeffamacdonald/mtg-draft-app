# frozen_string_literal: true

module Decklists
  # Cube cards on a user's decklist that the participant doesn't own and nobody has picked:
  # the participant's queue (private, so only for their own user) and cards the user added.
  # There are none once the draft is complete.
  class UnownedCards
    def self.call(draft_participant:, user:)
      new(draft_participant:, user:).call
    end

    def initialize(draft_participant:, user:)
      @draft_participant = draft_participant
      @user = user
    end

    def call
      return CubeCard.none if draft_participant.draft.completed?

      picked_ids = ParticipantPick.where(draft_id: draft_participant.draft_id).where.not(cube_card_id: nil).select(:cube_card_id)
      CubeCard.where(id: queued_ids).or(CubeCard.where(id: added_ids)).where.not(id: picked_ids)
    end

    private

    attr_reader :draft_participant, :user

    def queued_ids
      return QueuedPick.none.select(:cube_card_id) unless draft_participant.user_id == user.id

      draft_participant.queued_picks.select(:cube_card_id)
    end

    def added_ids
      DecklistEntry.added.joins(:decklist)
        .where(decklists: { draft_participant_id: draft_participant.id, user_id: user.id })
        .where.not(cube_card_id: nil).select(:cube_card_id)
    end
  end
end
