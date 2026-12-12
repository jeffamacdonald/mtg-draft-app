# frozen_string_literal: true

module Decklists
  # Cards that can be added to a decklist: cube cards nobody has picked (and not already on the
  # user's list as unowned) matching the query, plus basic lands. Only basic lands once the draft is complete. Needs at least 2 characters.
  class SearchCards
    MIN_LENGTH = 2
    LIMIT = 10
    Result = Struct.new(:cube_cards, :basic_lands)

    def self.call(draft_participant:, user:, query:)
      new(draft_participant:, user:, query:).call
    end

    def initialize(draft_participant:, user:, query:)
      @draft_participant = draft_participant
      @user = user
      @query = query.to_s.strip
    end

    def call
      return Result.new([], []) if query.length < MIN_LENGTH

      Result.new(draft.completed? ? [] : cube_cards, AddCard::BASIC_LANDS.select { |name| name.downcase.include?(query.downcase) })
    end

    private

    attr_reader :draft_participant, :user, :query

    delegate :draft, to: :draft_participant

    def cube_cards
      picked_ids = draft.participant_picks.where.not(cube_card_id: nil).select(:cube_card_id)
      draft.cube.cube_cards.active.joins(:card).includes(:card)
        .where("cards.name ILIKE ?", "%#{CubeCard.sanitize_sql_like(query)}%")
        .where.not(id: picked_ids)
        .where.not(id: UnownedCards.call(draft_participant:, user:).select(:id))
        .order("cards.name").limit(LIMIT)
    end
  end
end
