# frozen_string_literal: true

module Decklists
  # Adds an unpicked cube card or a basic land to a decklist. Once the draft is complete only
  # basic lands can be added. On the participant's own list a
  # cube card goes to the end of their queue; otherwise it becomes an "added" entry.
  class AddCard
    BASIC_LANDS = %w[Plains Island Swamp Mountain Forest].freeze
    BASIC_LAND_SET = "leb" # Limited Edition Beta

    class NotAllowed < StandardError; end

    def self.call(decklist:, cube_card_id: nil, basic_land: nil)
      new(decklist:, cube_card_id:, basic_land:).call
    end

    def initialize(decklist:, cube_card_id:, basic_land:)
      @decklist = decklist
      @cube_card_id = cube_card_id
      @basic_land = basic_land
    end

    def call
      raise NotAllowed, "Only basic lands can be added after the draft" if draft.completed? && basic_land.blank?

      basic_land.present? ? add_basic_land : add_cube_card
    end

    private

    attr_reader :decklist, :cube_card_id, :basic_land

    delegate :draft_participant, to: :decklist
    delegate :draft, to: :draft_participant

    def own_list?
      decklist.user_id == draft_participant.user_id
    end

    def add_cube_card
      cube_card = draft.cube.cube_cards.active.find(cube_card_id)
      raise NotAllowed, "That card has been picked" if draft.participant_picks.exists?(cube_card_id: cube_card.id)

      if own_list?
        queue(cube_card)
      else
        entry = decklist.entries.find_or_initialize_by(cube_card:)
        entry.assign_attributes(zone: "side", column: [ cube_card.custom_cmc.to_i, 7 ].min, position: next_position("side", 0)) if entry.new_record? || entry.source == "placed"
        entry.update!(source: "added")
      end
    end

    def queue(cube_card)
      return if draft_participant.queued_picks.exists?(cube_card_id: cube_card.id)

      draft_participant.queued_picks.create!(cube_card:, priority_number: (draft_participant.queued_picks.maximum(:priority_number) || 0) + 1)
    end

    def add_basic_land
      raise NotAllowed, "Unknown basic land" unless BASIC_LANDS.include?(basic_land)

      card = Card.find_or_initialize_by(name: basic_land)
      # Only decklist entries show a basic land's default image, so it can be switched to Beta
      card.update!(Clients::Scryfall.new.get_card(basic_land, BASIC_LAND_SET).card_attributes) unless card.default_set == BASIC_LAND_SET
      decklist.entries.create!(card:, source: "added", zone: "side", column: 0, position: next_position("side", 0))
    end

    def next_position(zone, column)
      (decklist.entries.where(zone:, column:).maximum(:position) || -1) + 1
    end
  end
end
