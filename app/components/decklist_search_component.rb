# frozen_string_literal: true

# Search box for adding cards to a decklist. Results load into a Turbo frame.
class DecklistSearchComponent < ViewComponent::Base
  attr_reader :draft_participant, :user

  def initialize(draft_participant:, user:)
    @draft_participant = draft_participant
    @user = user
  end

  def render?
    !draft_participant.draft.completed?
  end

  def own_list?
    draft_participant.user_id == user.id
  end

  def search_url
    helpers.search_draft_participant_decklist_path(draft_participant)
  end
end
