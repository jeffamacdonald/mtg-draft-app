class DraftAvailabilitiesController < ApplicationController
  before_action :find_draft

  def show
    @draft_dates = @draft.draft_dates.upcoming_first.includes(:responses)
    @own_responses = DraftDateResponse.where(draft_date: @draft_dates, user: current_user).index_by(&:draft_date_id)
  end

  def update
    Drafts::SaveAvailability.call(draft: @draft, user: current_user, responses: responses_param)
    redirect_to draft_path(@draft), status: :see_other
  end

  private

  def find_draft
    @draft = Draft.find(params[:draft_id])
    redirect_to draft_path(@draft) unless @draft.unstarted?
  end

  def responses_param
    params.fetch(:responses, {}).permit!.to_h
  end
end
