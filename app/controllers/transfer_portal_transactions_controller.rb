class TransferPortalTransactionsController < ApplicationController
	before_action :set_draft, only: [:index, :create]
	before_action :set_transfer_portal_transaction, only: [:accept, :cancel, :reject]
	before_action :require_transfers_allowed, only: :create
	before_action :authorize_offer, only: :create
	before_action :require_counterparty, only: [ :accept, :reject ]
	before_action :require_party, only: :cancel
	before_action :require_pending, only: [ :accept, :reject ]
	before_action :require_active, only: :cancel

	def index
		@draft_participant = @draft.draft_participants.find_by(user: current_user)
	end

	def new
		@draft_participant = DraftParticipant.find(params[:draft_participant_id])
	  @sender = @draft_participant.draft.draft_participants.find_by(user: current_user)

	  render turbo_stream: turbo_stream.replace(
	    "transfer-portal-draft-participants",
	    render_to_string(
	      TransferPortalTransactionFormComponent.new(
	        sender: @sender,
	        receiver: @draft_participant
	      )
	    )
	  )
	end

	def create
		offerer_participant = @draft.draft_participants.find_by(user: current_user)
		ActiveRecord::Base.transaction do
			transfer_portal_transaction = TransferPortalTransaction.create!(draft: @draft, offerer: offerer_participant)

			params["offerer_participant_pick_ids"].each do |participant_pick_id|
				transfer_portal_transaction.transfer_portal_transaction_offerings.create!(
					sender_id: offerer_participant.id,
					receiver_id: params[:draft_participant_id],
					participant_pick_id:
				)
			end

			params["offeree_participant_pick_ids"].each do |participant_pick_id|
				transfer_portal_transaction.transfer_portal_transaction_offerings.create!(
					receiver_id: offerer_participant.id,
					sender_id: params[:draft_participant_id],
					participant_pick_id:
				)
			end
			# TransferPortalMailer.transfer_proposed_email(transfer_portal_transaction).deliver_now
		end

		flash[:success] = "Offer sent!"
		redirect_to draft_path(@draft)
	rescue ActiveRecord::RecordInvalid => ex
		flash[:error] = ex.record.errors.full_messages.join(", ")
		redirect_to draft_transfer_portal_transactions_path(@draft)
	end

	def accept
		@transfer_portal_transaction.accept!

		flash[:success] = "Accepted offer will be transfered in 2 business days"
		redirect_to draft_path(@transfer_portal_transaction.draft)
	end

	def cancel
		@transfer_portal_transaction.cancel!

		flash[:success] = "Offer canceled!"
		redirect_to draft_path(@transfer_portal_transaction.draft)
	end

	def reject
		@transfer_portal_transaction.reject!

		flash[:success] = "Offer rejected!"
		redirect_to draft_path(@transfer_portal_transaction.draft)
	end

	private

	def set_draft
		@draft = Draft.find params[:draft_id]
	end

	def set_transfer_portal_transaction
		@transfer_portal_transaction = TransferPortalTransaction.find params[:id]
	end

	# You offer as your own drafter, to another drafter in this draft, trading only
	# picks that each side holds
	def authorize_offer
		offerer = @draft.draft_participants.find_by(user: current_user)
		receiver = @draft.draft_participants.find_by(id: params[:draft_participant_id])
		return if offerer && receiver && offerer != receiver &&
			holds_picks?(offerer, params[:offerer_participant_pick_ids]) &&
			holds_picks?(receiver, params[:offeree_participant_pick_ids])

		reject_access(@draft)
	end

	def holds_picks?(draft_participant, participant_pick_ids)
		ids = Array(participant_pick_ids).uniq
		draft_participant.participant_picks.where(id: ids).count == ids.size
	end

	# The other side of the trade
	def require_counterparty
		participant = current_trade_participant
		return if participant != @transfer_portal_transaction.offerer && @transfer_portal_transaction.involves?(participant)

		reject_access(@transfer_portal_transaction.draft)
	end

	# Either side of the trade
	def require_party
		return if @transfer_portal_transaction.involves?(current_trade_participant)

		reject_access(@transfer_portal_transaction.draft)
	end

	def current_trade_participant
		@transfer_portal_transaction.draft.draft_participants.find_by(user: current_user)
	end

	def require_transfers_allowed
		reject_access(@draft, "Transfers are turned off for this draft.") unless @draft.transfers_allowed?
	end

	# Only an offer still awaiting an answer can be accepted or rejected
	def require_pending
		reject_closed_trade unless @transfer_portal_transaction.pending?
	end

	# A trade can be canceled until it is confirmed, rejected or already canceled
	def require_active
		reject_closed_trade unless @transfer_portal_transaction.pending? || @transfer_portal_transaction.accepted?
	end

	def reject_closed_trade
		reject_access(@transfer_portal_transaction.draft, "This trade can no longer be changed that way.")
	end

	def reject_access(draft, message = "You can't do that with this trade.")
		flash[:error] = message
		redirect_to draft_path(draft), status: :see_other
	end
end
