require "rails_helper"

RSpec.describe TransferPortalTransactionsController, type: :request do
  let(:user) { create(:user) }
  let(:transfers_allowed) { true }
  let(:draft) { create(:draft, status: DraftStatus.active, transfers_allowed:) }
  let(:offerer) { create(:draft_participant, draft:) }
  let(:receiver) { create(:draft_participant, draft:) }
  let(:bystander) { create(:draft_participant, draft:) }
  let!(:offerer_pick) { create(:participant_pick, draft_participant: offerer) }
  let!(:receiver_pick) { create(:participant_pick, draft_participant: receiver) }
  let!(:bystander_pick) { create(:participant_pick, draft_participant: bystander) }

  def sign_in_as(draft_participant)
    sign_in draft_participant.user
  end

  def expect_rejection
    expect(response).to redirect_to(draft_path(draft))
    expect(flash[:error]).to include("can't do that")
  end

  describe "POST #create" do
    let(:offer) do
      {
        draft_participant_id: receiver.id,
        offerer_participant_pick_ids: [ offerer_pick.id ],
        offeree_participant_pick_ids: [ receiver_pick.id ]
      }
    end

    def submit(params)
      post draft_transfer_portal_transactions_path(draft), params:
    end

    it "creates an offer from your own drafter" do
      sign_in_as(offerer)

      expect { submit(offer) }.to change(TransferPortalTransaction, :count).by(1)
      expect(TransferPortalTransaction.last.offerer).to eq offerer
    end

    context "when the draft has transfers turned off" do
      let(:transfers_allowed) { false }

      it "creates nothing" do
        sign_in_as(offerer)

        expect { submit(offer) }.not_to change(TransferPortalTransaction, :count)
        expect(flash[:error]).to include("turned off")
      end
    end

    shared_examples "a rejected offer" do
      it "creates nothing" do
        expect { submit(params) }.not_to change(TransferPortalTransaction, :count)
        expect_rejection
      end
    end

    context "when you are not in the draft" do
      before { sign_in user }
      let(:params) { offer }

      it_behaves_like "a rejected offer"
    end

    context "when offering a pick you do not hold" do
      before { sign_in_as(offerer) }
      let(:params) { offer.merge(offerer_participant_pick_ids: [ bystander_pick.id ]) }

      it_behaves_like "a rejected offer"
    end

    context "when requesting a pick the receiver does not hold" do
      before { sign_in_as(offerer) }
      let(:params) { offer.merge(offeree_participant_pick_ids: [ bystander_pick.id ]) }

      it_behaves_like "a rejected offer"
    end

    context "when the receiver is yourself" do
      before { sign_in_as(offerer) }
      let(:params) { offer.merge(draft_participant_id: offerer.id, offeree_participant_pick_ids: [ offerer_pick.id ]) }

      it_behaves_like "a rejected offer"
    end
  end

  describe "acting on an offer" do
    let!(:transaction) { create(:transfer_portal_transaction, draft:, offerer:) }

    before do
      create(:transfer_portal_transaction_offering, transfer_portal_transaction: transaction,
        sender: offerer, receiver:, participant_pick: offerer_pick)
    end

    { accept: :accept!, reject: :reject!, cancel: :cancel! }.each do |action, method|
      allowed = action == :cancel ? [ :offerer, :receiver ] : [ :receiver ]

      describe "POST ##{action}" do
        def act(action)
          post public_send("#{action}_transfer_portal_transaction_path", transaction)
        end

        allowed.each do |party|
          it "is allowed for the #{party}" do
            sign_in_as(public_send(party))
            expect_any_instance_of(TransferPortalTransaction).to receive(method)

            act(action)

            expect(response).to redirect_to(draft_path(draft))
            expect(flash[:error]).to be_nil
          end
        end

        ([ :offerer, :receiver, :bystander ] - allowed).each do |other|
          it "is rejected for the #{other}" do
            sign_in_as(public_send(other))
            expect_any_instance_of(TransferPortalTransaction).not_to receive(method)

            act(action)

            expect_rejection
          end
        end

        it "is rejected for someone outside the draft" do
          sign_in user
          expect_any_instance_of(TransferPortalTransaction).not_to receive(method)

          act(action)

          expect_rejection
        end
      end
    end
  end

  describe "acting on a trade in the wrong state" do
    def trade_with_status(status)
      create(:transfer_portal_transaction, draft:, offerer:, status:).tap do |transaction|
        create(:transfer_portal_transaction_offering, transfer_portal_transaction: transaction,
          sender: offerer, receiver:, participant_pick: offerer_pick)
      end
    end

    # action => [ model method, statuses it is refused in ]
    {
      accept: [ :accept!, %w[accepted rejected canceled confirmed] ],
      reject: [ :reject!, %w[accepted rejected canceled confirmed] ],
      cancel: [ :cancel!, %w[rejected canceled confirmed] ]
    }.each do |action, (method, statuses)|
      statuses.each do |status|
        it "refuses to #{action} a #{status} trade" do
          transaction = trade_with_status(status)
          sign_in_as(receiver)
          expect_any_instance_of(TransferPortalTransaction).not_to receive(method)

          post public_send("#{action}_transfer_portal_transaction_path", transaction)

          expect(response).to redirect_to(draft_path(draft))
          expect(flash[:error]).to include("no longer be changed")
        end
      end
    end

    it "allows an accepted trade to be canceled" do
      transaction = trade_with_status("accepted")
      sign_in_as(receiver)
      expect_any_instance_of(TransferPortalTransaction).to receive(:cancel!)

      post cancel_transfer_portal_transaction_path(transaction)

      expect(flash[:error]).to be_nil
    end
  end

  describe "GET #index" do
    let!(:transaction) { create(:transfer_portal_transaction, draft:, offerer:, status: "accepted") }
    let(:cancel_button) { "form[action='#{cancel_transfer_portal_transaction_path(transaction)}']" }

    before do
      create(:transfer_portal_transaction_offering, transfer_portal_transaction: transaction,
        sender: offerer, receiver:, participant_pick: offerer_pick)
    end

    it "shows Cancel to both drafters in the trade but not to others" do
      { offerer => 1, receiver => 1, bystander => 0 }.each do |participant, count|
        sign_in_as(participant)
        get draft_transfer_portal_transactions_path(draft)

        expect(Nokogiri::HTML(response.body).css(cancel_button).size).to eq(count)
      end
    end
  end
end
