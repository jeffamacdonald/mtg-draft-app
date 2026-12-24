# frozen_string_literal: true

class DraftListComponent < ViewComponent::Base
  def initialize(user:)
    user_draft_ids = user.drafts.select(:id)
    newest_first = { created_at: :desc }
    @active_drafts = user.drafts.where.not(status: DraftStatus.completed).order(newest_first)
    @completed_drafts = user.drafts.completed.order(newest_first)
    @pending_drafts = Draft.unstarted.where.not(id: user_draft_ids).order(newest_first)
    @spectator_drafts = Draft.where(status: [ DraftStatus.active, DraftStatus.completed ]).where.not(id: user_draft_ids).order(newest_first)
  end

  private

  # Tabs in display order; the first one is shown by default.
  def tabs
    [
      { key: "active", label: "Active", drafts: @active_drafts },
      { key: "completed", label: "Completed", drafts: @completed_drafts },
      { key: "join", label: "Join", drafts: @pending_drafts, status_labels: { DraftStatus.pending => "not open yet" } },
      { key: "spectate", label: "Spectate", drafts: @spectator_drafts, status_labels: { DraftStatus.completed => "completed" } }
    ]
  end

  def draft_label(draft, tab)
    status_label = tab[:status_labels]&.fetch(draft.status, nil)
    status_label ? "#{draft.name} (#{status_label})" : draft.name
  end
end
