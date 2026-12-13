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

  # Stats for the whole pool, or for the main deck the current user has sorted
  def metrics
    @draft_participant = DraftParticipant.find(params[:draft_participant_id])
    @scope = params[:scope] == "main" ? "main" : "pool"
    items = if @scope == "main"
      Decklists::Layout.call(draft_participant: @draft_participant, user: current_user).zones["main"].flatten
    else
      @draft_participant.cube_cards.includes(:card).to_a
    end
    @metrics = Decklists::Metrics.call(items:)
  end

  def search
    @draft_participant = DraftParticipant.find(params[:draft_participant_id])
    @results = Decklists::SearchCards.call(draft_participant: @draft_participant, user: current_user, query: params[:q])
  end
end
