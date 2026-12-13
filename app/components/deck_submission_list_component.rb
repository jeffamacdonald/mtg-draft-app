# frozen_string_literal: true

# A participant's submitted main deck as text, in cmc columns, with repeated cards as "Name ×N".
# Only shown to the user who submitted it.
class DeckSubmissionListComponent < ViewComponent::Base
  LAST_COLUMN = 7

  attr_reader :draft_participant, :user

  def initialize(draft_participant:, user:)
    @draft_participant = draft_participant
    @user = user
  end

  def render?
    submission.present? && submission.submitted_by_id == user.id
  end

  def submission
    return @_submission if defined?(@_submission)

    @_submission = DeckSubmission.includes(entries: [ { cube_card: :card }, :card ]).find_by(draft_participant:)
  end

  def context
    @_context ||= MagicCardContext.for_view_only(text_only: true)
  end

  def main_entries
    @_main_entries ||= submission.entries.select { |entry| entry.zone == "main" }
  end

  # Eight columns (cmc 0 to 6, then 7+) of [entry, copies] pairs, sorted by name
  def columns
    @_columns ||= begin
      columns = Array.new(LAST_COLUMN + 1) { [] }
      main_entries.group_by { |entry| [ entry.cube_card_id, entry.card_id ] }.values
        .map { |copies| [ copies.first, copies.size ] }
        .sort_by { |entry, _| entry.name }
        .each { |entry, copies| columns[[ entry.cmc, LAST_COLUMN ].min] << [ entry, copies ] }
      columns
    end
  end

  def column_title(index)
    index == LAST_COLUMN ? "#{LAST_COLUMN}+" : index.to_s
  end

  # Cube cards open the usual card view; basic lands have no card page
  def link_url(entry)
    entry.cube_card ? context.card_route_path(entry.cube_card) : "#"
  end
end
