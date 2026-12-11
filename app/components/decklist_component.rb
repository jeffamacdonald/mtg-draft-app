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

  def layout
    @_layout ||= Decklists::Layout.call(draft_participant:, user:)
  end

  def zones
    layout.zones
  end

  # Unowned cards open the queue modal, which has the Remove from Queue button.
  def link_url(cube_card)
    return unless unowned?(cube_card)

    helpers.new_queued_pick_path(cube_card_id: cube_card.id, draft_participant_id: draft_participant.id)
  end

  def unowned?(cube_card)
    layout.unowned_ids.include?(cube_card.id)
  end

  def zone_title(zone)
    ZONE_TITLES.fetch(zone)
  end

  def update_url
    helpers.draft_participant_decklist_path(draft_participant)
  end
end
