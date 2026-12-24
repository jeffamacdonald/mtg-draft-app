class DraftParticipantsController < ApplicationController
  before_action :authorize_settings, only: [ :edit, :update ]
  before_action :authorize_removal, only: :destroy

  def new
    @draft = Draft.find(params[:draft_id])
  end

  def create
    draft_participant = DraftParticipant.create(create_params)
    draft_participant.set_display_color!
    redirect_to draft_path(draft_participant.draft)
  end

  def edit
  end

  def update
    @draft_participant.update!(update_params)

    respond_to do |format|
      format.turbo_stream { flash.now[:success] = "Settings saved" }
      format.html do
        flash[:success] = "Settings saved"
        redirect_to draft_path(@draft_participant.draft)
      end
    end
  end

  def destroy
    if !@draft_participant.draft.pending?
      flash[:error] = "Can only remove participants from a pending draft."
    elsif @draft_participant.user == current_user
      flash[:error] = "You can't remove yourself from your own draft."
    else
      Drafts::RemoveParticipant.call(draft_participant: @draft_participant)
    end
    redirect_to draft_path(@draft_participant.draft), status: :see_other
  end

  def picks
    @draft_participant = DraftParticipant.find(params[:id])
  end

  def pick_queue
    @draft_participant = DraftParticipant.find(params[:id])

    redirect_to draft_path(@draft_participant.draft) if @draft_participant.user != current_user
  end

  private

  def authorize_settings
    @draft_participant = DraftParticipant.find(params[:id])
    require_own_draft_participant(@draft_participant)
  end

  def authorize_removal
    @draft_participant = DraftParticipant.find(params[:id])
    return if @draft_participant.draft.owner == current_user

    flash[:error] = "Only the draft owner can remove participants."
    redirect_to draft_path(@draft_participant.draft), status: :see_other
  end

  def create_params
    params.require(:draft_participant).permit(
      :draft_id,
      :user_id,
      :display_name
    )
  end

  def update_params
    params.require(:draft_participant).permit(
      :display_name,
      :queue_active,
      :queue_minute_delay
    )
  end
end
