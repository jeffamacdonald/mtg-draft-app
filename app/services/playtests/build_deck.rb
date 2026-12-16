# frozen_string_literal: true

module Playtests
  # The cards (one hash per copy) in the main zone of the user's decklist for a participant,
  # in the shape the playtest page needs.
  class BuildDeck
    def self.call(draft_participant:, user:)
      new(draft_participant:, user:).call
    end

    def initialize(draft_participant:, user:)
      @draft_participant = draft_participant
      @user = user
    end

    def call
      Decklists::Layout.call(draft_participant:, user:).zones["main"].flatten.map do |item|
        { name: item.card.name, image: item.image_url, type: item.card.type_line, layout: item.card.layout }
      end
    end

    private

    attr_reader :draft_participant, :user
  end
end
