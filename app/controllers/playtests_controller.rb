class PlaytestsController < ApplicationController
  layout "playtest"

  before_action :set_draft_participant
  before_action -> { require_draft_participant(@draft_participant.draft) }

  def show
    @opponents = @draft_participant.draft.draft_participants.order(:display_name)
    @opponent = @opponents.find_by(id: params[:opponent_id])
    @decks = [ @draft_participant, @opponent ].compact.map do |participant|
      { name: participant.display_name, cards: Playtests::BuildDeck.call(draft_participant: participant, user: current_user) }
    end
  end

  private

  def set_draft_participant
    @draft_participant = DraftParticipant.find(params[:draft_participant_id])
  end
end
