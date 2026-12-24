class DraftDatesController < ApplicationController
  before_action :find_draft
  before_action :require_unstarted_draft_owner

  def create
    Drafts::AddDates.call(draft: @draft, start_date: parse_date(params[:start_date]), end_date: parse_date(params[:end_date]), weekdays: Array(params[:weekdays]).map(&:to_i))
    redirect_to draft_availability_path(@draft), status: :see_other
  rescue Drafts::AddDates::Invalid => e
    flash[:error] = e.message
    redirect_to draft_availability_path(@draft), status: :see_other
  end

  def destroy
    @draft.draft_dates.find(params[:id]).destroy
    redirect_to draft_availability_path(@draft), status: :see_other
  end

  private

  def parse_date(value)
    Date.iso8601(value.to_s)
  rescue Date::Error
    nil
  end

  def find_draft
    @draft = Draft.find(params[:draft_id])
  end

  def require_unstarted_draft_owner
    return if @draft.owner == current_user && @draft.unstarted?

    redirect_to draft_path(@draft), status: :see_other
  end
end
