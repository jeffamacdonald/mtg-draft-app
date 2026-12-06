class ParticipantsListComponent < ViewComponent::Base
  attr_reader :draft

  def initialize(draft:, current_user: nil)
    @draft = draft
    @current_user = current_user
  end

  def can_add?
    draft.status == DraftStatus.pending && draft.owner == @current_user
  end

  def available_users
    User.where.not(id: draft.draft_participants.select(:user_id)).order(:username)
  end
end
