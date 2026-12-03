class DraftImagesController < ApplicationController
  before_action :set_draft_image, only: [ :show, :update, :destroy ]
  before_action :require_image_editor, only: [ :create, :update, :destroy ]

  def create
    participant_pick = draft.participant_picks.find(params[:participant_pick_id])
    Drafts::AddImage.call(draft:, participant_pick:, file: params[:file])

    head :created
  rescue Drafts::AddImage::Rejected => e
    render plain: e.message, status: :unprocessable_entity
  end

  def show
    # An image's file never changes
    expires_in 1.year
    send_file @draft_image.file.service.path_for(@draft_image.file.key),
      type: @draft_image.file.content_type, disposition: "inline"
  end

  def update
    return head :unprocessable_entity unless draft.active?

    participant_pick = draft.participant_picks.find(params[:participant_pick_id])
    Drafts::MoveImage.call(draft_image: @draft_image, participant_pick:, **placement_params)

    head :ok
  rescue ActiveRecord::RecordInvalid
    head :unprocessable_entity
  end

  def destroy
    Drafts::RemoveImage.call(draft_image: @draft_image)

    render turbo_stream: turbo_stream.remove("draft_image_#{@draft_image.id}")
  end

  private

  def set_draft_image
    @draft_image = DraftImage.find(params[:id])
  end

  def placement_params
    params.permit(:offset_x, :offset_y, :width).to_h.symbolize_keys.slice(:offset_x, :offset_y, :width)
  end

  def draft
    @draft ||= @draft_image ? @draft_image.draft : Draft.find(params[:draft_id])
  end

  def require_image_editor
    head :forbidden unless draft.draft_participants.exists?(user: current_user)
  end
end
