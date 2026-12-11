# frozen_string_literal: true

module Decklists
  # Saves the full, ordered contents of one column. Cards that aren't in the pool (or the
  # user's own queue) are ignored.
  class SortColumn
    def self.call(decklist:, zone:, column:, cube_card_ids:)
      new(decklist:, zone:, column:, cube_card_ids:).call
    end

    def initialize(decklist:, zone:, column:, cube_card_ids:)
      @decklist = decklist
      @zone = zone
      @column = column
      @cube_card_ids = cube_card_ids
    end

    def call
      draft_participant = decklist.draft_participant
      pool_ids = draft_participant.cube_cards.where(id: cube_card_ids).pluck(:id) +
        QueuedCards.call(draft_participant:, user: decklist.user).where(id: cube_card_ids).pluck(:id)
      entries = decklist.entries.where(cube_card_id: pool_ids).index_by(&:cube_card_id)

      DecklistEntry.transaction do
        cube_card_ids.select { |id| pool_ids.include?(id) }.each.with_index do |cube_card_id, position|
          entry = entries[cube_card_id] || decklist.entries.new(cube_card_id:)
          entry.update!(zone:, column:, position:)
        end
      end
    end

    private

    attr_reader :decklist, :zone, :column, :cube_card_ids
  end
end
