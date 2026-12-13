# frozen_string_literal: true

module DeckSubmissions
  # Copies the user's decklist for a participant's pool into that participant's submission.
  # Needs a completed draft and at least 40 cards in the main deck. An existing submission
  # can no longer be updated once the draft has a tournament.
  class Submit
    MIN_MAIN_CARDS = 40

    class NotAllowed < StandardError; end

    def self.call(draft_participant:, user:)
      new(draft_participant:, user:).call
    end

    def initialize(draft_participant:, user:)
      @draft_participant = draft_participant
      @user = user
    end

    def call
      raise NotAllowed, "The draft isn't complete yet" unless draft.completed?
      raise NotAllowed, "Only the player of this deck can submit it" unless Pilot.call(draft_participant:) == user.id

      submission = DeckSubmission.find_or_initialize_by(draft_participant:)
      raise NotAllowed, "Submissions can't be updated once the tournament has been created" if submission.persisted? && draft.tournament.present?

      zones = Decklists::Layout.call(draft_participant:, user:).zones
      raise NotAllowed, "Your main deck needs at least #{MIN_MAIN_CARDS} cards" if zones["main"].sum(&:size) < MIN_MAIN_CARDS

      DeckSubmission.transaction do
        submission.update!(submitted_by: user)
        submission.entries.delete_all
        zones.each { |zone, columns| add_entries(submission, zone, columns.flatten) }
      end
      submission
    end

    private

    attr_reader :draft_participant, :user

    delegate :draft, to: :draft_participant

    def add_entries(submission, zone, items)
      items.each.with_index do |item, position|
        attributes = item.is_a?(DecklistEntry) ? { card_id: item.card_id } : { cube_card_id: item.id }
        submission.entries.create!(zone:, position:, **attributes)
      end
    end
  end
end
