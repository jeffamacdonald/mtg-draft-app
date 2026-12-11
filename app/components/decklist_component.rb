# frozen_string_literal: true

class DecklistComponent < ViewComponent::Base
  ZONE_TITLES = { "main" => "Main Deck", "side" => "Sideboard" }.freeze

  attr_reader :draft_participant, :user

  def initialize(draft_participant:, user:)
    @draft_participant = draft_participant
    @user = user
  end

  def context
    @_context ||= MagicCardContext.for_view_only
  end

  def zones
    @_zones ||= Decklists::Layout.call(draft_participant:, user:)
  end

  def zone_title(zone)
    ZONE_TITLES.fetch(zone)
  end

  def update_url
    helpers.draft_participant_decklist_path(draft_participant)
  end
end
