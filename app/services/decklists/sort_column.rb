# frozen_string_literal: true

module Decklists
  # Saves the full, ordered contents of one column. Items are cube card ids, or "entry:<id>"
  # for basic lands. Cards that aren't in the pool or the user's unowned cards are ignored.
  class SortColumn
    ENTRY_PREFIX = "entry:"

    def self.call(decklist:, zone:, column:, items:)
      new(decklist:, zone:, column:, items:).call
    end

    def initialize(decklist:, zone:, column:, items:)
      @decklist = decklist
      @zone = zone
      @column = column
      @items = items
    end

    def call
      draft_participant = decklist.draft_participant
      cube_card_ids = items.reject { |item| item.start_with?(ENTRY_PREFIX) }
      pool_ids = draft_participant.cube_cards.where(id: cube_card_ids).pluck(:id) +
        UnownedCards.call(draft_participant:, user: decklist.user).where(id: cube_card_ids).pluck(:id)
      entries = decklist.entries.where(cube_card_id: pool_ids).index_by(&:cube_card_id)
      basic_entries = decklist.entries.where(cube_card_id: nil).index_by { |entry| "#{ENTRY_PREFIX}#{entry.id}" }

      DecklistEntry.transaction do
        items.select { |item| pool_ids.include?(item) || basic_entries.key?(item) }.each.with_index do |item, position|
          entry = basic_entries[item] || entries[item] || decklist.entries.new(cube_card_id: item)
          entry.update!(zone:, column:, position:)
        end
      end
    end

    private

    attr_reader :decklist, :zone, :column, :items
  end
end
