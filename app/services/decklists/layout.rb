# frozen_string_literal: true

module Decklists
  # Arranges a participant's pool into zones of columns of cube cards. Cards with no saved
  # entry (e.g. new picks) fall into the sideboard column for their cmc (7+ share the last).
  # The user's own queued cards that aren't owned yet are included and listed in unowned_ids.
  class Layout
    MIN_COLUMNS = 8
    Result = Struct.new(:zones, :unowned_ids)

    def self.call(draft_participant:, user:)
      new(draft_participant:, user:).call
    end

    def initialize(draft_participant:, user:)
      @draft_participant = draft_participant
      @user = user
    end

    def call
      owned = draft_participant.cube_cards.includes(:card).to_a
      unowned = QueuedCards.call(draft_participant:, user:).includes(:card).to_a
      cube_cards = owned + unowned
      entries = DecklistEntry.joins(:decklist)
        .where(decklists: { draft_participant_id: draft_participant.id, user_id: user.id })
        .index_by(&:cube_card_id)
      placed, unplaced = cube_cards.partition { |cube_card| entries.key?(cube_card.id) }

      zones = DecklistEntry::ZONES.index_with { [] }
      placed.sort_by { |cube_card| entries[cube_card.id].position }.each do |cube_card|
        entry = entries[cube_card.id]
        (zones[entry.zone][entry.column] ||= []) << cube_card
      end
      unplaced.sort_by { |cube_card| cube_card.card.name }.each do |cube_card|
        (zones["side"][[ cube_card.custom_cmc.to_i, MIN_COLUMNS - 1 ].min] ||= []) << cube_card
      end

      zones = zones.transform_values { |columns| Array.new([ columns.size, MIN_COLUMNS ].max) { |i| columns[i] || [] } }
      Result.new(zones, unowned.map(&:id).to_set)
    end

    private

    attr_reader :draft_participant, :user
  end
end
