class DeckSubmissionsController < ApplicationController
  def create
    draft_participant = DraftParticipant.find(params[:draft_participant_id])

    begin
      DeckSubmissions::Submit.call(draft_participant:, user: current_user)
      flash[:success] = "Decklist submitted"
    rescue DeckSubmissions::Submit::NotAllowed => e
      flash[:error] = e.message
    end

    redirect_to picks_draft_participant_path(draft_participant), status: :see_other
  end
end
