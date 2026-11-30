class TransferPortalTransactionComponent < ViewComponent::Base
	def initialize(transfer_portal_transaction:, pending_actions: false, cancel_action: false, draft_participant: nil)
		@transfer_portal_transaction = transfer_portal_transaction
		@pending_actions = pending_actions
		@cancel_action = cancel_action
		@draft_participant = draft_participant
	end

	# Only the drafters in the trade may cancel it
	def show_cancel?
		@cancel_action && @transfer_portal_transaction.involves?(@draft_participant)
	end
end