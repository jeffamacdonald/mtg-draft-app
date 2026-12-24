class ParticipantsListComponent < ViewComponent::Base
  attr_reader :draft

  def initialize(draft:, current_user: nil)
    @draft = draft
    @current_user = current_user
  end

  def can_manage?
    draft.status == DraftStatus.pending && draft.owner == @current_user
  end

  def can_remove?(draft_participant)
    can_manage? && draft_participant.user_id != draft.user_id
  end

  def available_users
    User.where.not(id: draft.draft_participants.select(:user_id)).order(:username)
  end
end
