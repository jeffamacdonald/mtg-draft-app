# frozen_string_literal: true

# The user's tournaments (from drafts they took part in), split into active and completed tabs.
class TournamentListComponent < ViewComponent::Base
  def initialize(user:)
    tournaments = Tournament.where(draft: user.drafts).includes(:draft).order(created_at: :desc)
    @active_tournaments = tournaments.active
    @completed_tournaments = tournaments.completed
  end

  private

  # Tabs in display order; the first one is shown by default.
  def tabs
    [
      { key: "active", label: "Active", tournaments: @active_tournaments },
      { key: "completed", label: "Completed", tournaments: @completed_tournaments }
    ]
  end
end
