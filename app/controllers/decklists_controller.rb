class DecklistsController < ApplicationController
  def update
    draft_participant = DraftParticipant.find(params[:draft_participant_id])
    decklist = Decklist.find_or_create_by!(draft_participant:, user: current_user)

    Decklists::SortColumn.call(
      decklist:,
      zone: params[:zone].to_s,
      column: params[:column].to_i,
      items: Array(params[:items]).map(&:to_s)
    )

    head :ok
  end

  def search
    @draft_participant = DraftParticipant.find(params[:draft_participant_id])
    @results = Decklists::SearchCards.call(draft_participant: @draft_participant, user: current_user, query: params[:q])
  end
end
