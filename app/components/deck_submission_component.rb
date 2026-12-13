# frozen_string_literal: true

# Submit (or update) button for a completed draft's decklist, shown to the deck's player.
class DeckSubmissionComponent < ViewComponent::Base
  attr_reader :draft_participant, :user

  def initialize(draft_participant:, user:)
    @draft_participant = draft_participant
    @user = user
  end

  def render?
    draft_participant.draft.completed? && DeckSubmissions::Pilot.call(draft_participant:) == user.id
  end

  def submission
    @_submission ||= DeckSubmission.find_by(draft_participant:)
  end

  def locked?
    submission.present? && draft_participant.draft.tournament.present?
  end

  def min_main_cards
    DeckSubmissions::Submit::MIN_MAIN_CARDS
  end

  def enough_cards?
    Decklists::Layout.call(draft_participant:, user:).zones["main"].sum(&:size) >= min_main_cards
  end

  def label
    submission ? "Update submission" : "Submit decklist"
  end

  def confirmation
    "Are you sure you want to #{submission ? "update your submitted" : "submit your"} list?"
  end

  def submit_url
    helpers.draft_participant_deck_submission_path(draft_participant)
  end
end
