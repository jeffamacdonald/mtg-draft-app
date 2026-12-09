# frozen_string_literal: true

class DraftListComponent < ViewComponent::Base
  def initialize(user:)
    user_draft_ids = user.drafts.select(:id)
    newest_first = { created_at: :desc }
    @active_drafts = user.drafts.where.not(status: DraftStatus.completed).order(newest_first)
    @completed_drafts = user.drafts.completed.order(newest_first)
    @pending_drafts = Draft.pending.where.not(id: user_draft_ids).order(newest_first)
    @spectator_drafts = Draft.where(status: [ DraftStatus.active, DraftStatus.completed ]).where.not(id: user_draft_ids).order(newest_first)
  end

  private

  # Tabs in display order; the first one is shown by default.
  def tabs
    [
      { key: "active", label: "Active", drafts: @active_drafts },
      { key: "completed", label: "Completed", drafts: @completed_drafts },
      { key: "join", label: "Join", drafts: @pending_drafts },
      { key: "spectate", label: "Spectate", drafts: @spectator_drafts, mark_completed: true }
    ]
  end
end
