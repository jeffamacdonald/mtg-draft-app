# frozen_string_literal: true

module Drafts
  # Adds a user to a draft that has not started, on the owner's behalf.
  class AddParticipant
    def self.call(draft:, user:)
      new(draft:, user:).call
    end

    def initialize(draft:, user:)
      @draft = draft
      @user = user
    end

    def call
      participant = draft.draft_participants.create!(user:, display_name: user.username)
      participant.set_display_color!
      participant
    end

    private

    attr_reader :draft, :user
  end
end
