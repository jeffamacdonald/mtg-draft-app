class DraftAvailabilityGridComponent < ViewComponent::Base
  CELL_CLASSES = { "yes" => "table-success", "maybe" => "table-warning", "no" => "table-danger" }.freeze
  CELL_LABELS = { "yes" => "Yes", "maybe" => "If need be", "no" => "No" }.freeze

  attr_reader :draft_dates, :users

  def initialize(draft:)
    @draft_dates = draft.draft_dates.upcoming_first.includes(responses: :user).to_a
    @users = @draft_dates.flat_map { |d| d.responses.map(&:user) }.uniq.sort_by(&:username)
    @responses = @draft_dates.flat_map(&:responses).index_by { |r| [r.draft_date_id, r.user_id] }
  end

  def render?
    draft_dates.any?
  end

  def response_for(draft_date, user)
    @responses[[draft_date.id, user.id]]&.response
  end

  # Dates with the most "yes" answers (ties broken by "if need be"), and nobody saying no.
  def best_dates
    @best_dates ||= begin
      scored = draft_dates.map { |d| [d, [d.count_for("yes"), d.count_for("maybe")]] }
      top = scored.map(&:last).max
      top == [0, 0] ? [] : scored.select { |_, score| score == top }.map(&:first)
    end
  end
end
