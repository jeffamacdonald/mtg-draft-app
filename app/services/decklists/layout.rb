# frozen_string_literal: true

module Decklists
  # Arranges a participant's pool into zones of columns of cards. Cards with no saved entry
  # (e.g. new picks) fall into the sideboard column for their cmc (7+ share the last).
  # The user's unowned cards (see UnownedCards) are included and listed in unowned_ids, and
  # entry_ids maps the cube cards they added to their entry ids. Basic lands are entries.
  class Layout
    MIN_COLUMNS = 8
    Result = Struct.new(:zones, :unowned_ids, :entry_ids)

    def self.call(draft_participant:, user:)
      new(draft_participant:, user:).call
    end

    def initialize(draft_participant:, user:)
      @draft_participant = draft_participant
      @user = user
    end

    def call
      owned = draft_participant.cube_cards.includes(:card).to_a
      unowned = UnownedCards.call(draft_participant:, user:).includes(:card).to_a
      entries = DecklistEntry.joins(:decklist).includes(:card)
        .where(decklists: { draft_participant_id: draft_participant.id, user_id: user.id }).to_a
      entry_for = entries.select(&:cube_card_id).index_by(&:cube_card_id)
      basic_lands = entries.reject(&:cube_card_id)
      placed, unplaced = (owned + unowned).partition { |cube_card| entry_for.key?(cube_card.id) }

      zones = DecklistEntry::ZONES.index_with { [] }
      positioned = placed.map { |cube_card| [ cube_card, entry_for[cube_card.id] ] } + basic_lands.map { |entry| [ entry, entry ] }
      positioned.sort_by { |_, entry| entry.position }.each do |item, entry|
        (zones[entry.zone][entry.column] ||= []) << item
      end
      unplaced.sort_by { |cube_card| cube_card.card.name }.each do |cube_card|
        (zones["side"][[ cube_card.custom_cmc.to_i, MIN_COLUMNS - 1 ].min] ||= []) << cube_card
      end

      zones = zones.transform_values { |columns| Array.new([ columns.size, MIN_COLUMNS ].max) { |i| columns[i] || [] } }
      Result.new(zones, unowned.map(&:id).to_set, entry_for.select { |_, entry| entry.source == "added" }.transform_values(&:id))
    end

    private

    attr_reader :draft_participant, :user
  end
end
