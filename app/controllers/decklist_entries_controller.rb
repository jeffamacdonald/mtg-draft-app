class DecklistEntriesController < ApplicationController
  before_action :find_draft_participant
  before_action :find_entry, only: [ :show, :destroy ]

  def show
  end

  def create
    decklist = Decklist.find_or_create_by!(draft_participant: @draft_participant, user: current_user)

    begin
      Decklists::AddCard.call(decklist:, cube_card_id: params[:cube_card_id], basic_land: params[:basic_land])
    rescue Decklists::AddCard::NotAllowed => e
      return render plain: e.message, status: :forbidden
    end

    render turbo_stream: [ refresh_decklist, turbo_stream.remove("search_result_#{params[:cube_card_id]}") ]
  end

  def destroy
    @entry.destroy!

    render turbo_stream: [ turbo_stream.update("modal", ""), refresh_decklist ]
  end

  private

  def find_draft_participant
    @draft_participant = DraftParticipant.find(params[:draft_participant_id])
  end

  # Only entries the user added themselves can be removed here; queued cards are removed from the queue
  def find_entry
    @entry = DecklistEntry.added.joins(:decklist)
      .where(decklists: { draft_participant_id: @draft_participant.id, user_id: current_user.id })
      .find(params[:id])
  end

  def refresh_decklist
    turbo_stream.replace("decklist", view_context.render(DecklistComponent.new(draft_participant: @draft_participant, user: current_user)))
  end
end
