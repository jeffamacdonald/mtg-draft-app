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

  # What a drag-and-drop item is called when saving: a cube card id, or "entry:<id>" for a basic land.
  def card_key(item)
    item.is_a?(DecklistEntry) ? "#{Decklists::SortColumn::ENTRY_PREFIX}#{item.id}" : item.id
  end

  # Queued cards open the queue modal (Remove from Queue); other added cards and basic lands
  # open a modal that removes the entry. Pool cards use the default card view.
  def link_url(item)
    return helpers.draft_participant_decklist_entry_path(draft_participant, item) if item.is_a?(DecklistEntry)
    return unless unowned?(item)

    if draft_participant.user_id == user.id
      helpers.new_queued_pick_path(cube_card_id: item.id, draft_participant_id: draft_participant.id)
    else
      helpers.draft_participant_decklist_entry_path(draft_participant, layout.entry_ids.fetch(item.id))
    end
  end

  def unowned?(item)
    !item.is_a?(DecklistEntry) && layout.unowned_ids.include?(item.id)
  end

  def zone_title(zone)
    ZONE_TITLES.fetch(zone)
  end

  def update_url
    helpers.draft_participant_decklist_path(draft_participant)
  end
end
