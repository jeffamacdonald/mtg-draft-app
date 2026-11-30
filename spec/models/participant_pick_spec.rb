# == Schema Information
#
# Table name: participant_picks
#
#  id                   :uuid             not null, primary key
#  comment              :string           default("")
#  pick_number          :integer          not null
#  round                :integer          not null
#  skipped              :boolean          default(FALSE)
#  created_at           :datetime         not null
#  updated_at           :datetime         not null
#  cube_card_id         :uuid
#  draft_id             :uuid             not null
#  draft_participant_id :uuid
#
# Indexes
#
#  index_participant_picks_on_card_and_round               (cube_card_id,round)
#  index_participant_picks_on_cube_card_id                 (cube_card_id)
#  index_participant_picks_on_draft_id_and_cube_card_id    (draft_id,cube_card_id) UNIQUE
#  index_participant_picks_on_draft_id_and_pick_number     (draft_id,pick_number) UNIQUE
#  index_participant_picks_on_draft_participant_id         (draft_participant_id)
#  index_participant_picks_on_participant_and_pick_number  (draft_participant_id,pick_number)
#  index_participant_picks_on_round                        (round)
#
# Foreign Keys
#
#  fk_rails_...  (cube_card_id => cube_cards.id)
#  fk_rails_...  (draft_id => drafts.id)
#  fk_rails_...  (draft_participant_id => draft_participants.id)
#
require 'rails_helper'

RSpec.describe ParticipantPick, type: :model do
  let!(:cube) { create :cube }
  let!(:draft) { create :draft, cube_id: cube.id }
  let!(:dp1) { create :draft_participant, draft_id: draft.id, queue_minute_delay: 60 }
  let!(:dp2) { create :draft_participant, draft_id: draft.id }

  describe 'validations' do
    context 'when card has already been picked' do
      let!(:cube_card) { create :cube_card, cube_id: cube.id }
      let!(:participant_pick_1) { create :participant_pick, draft_participant_id: dp1.id, cube_card_id: cube_card.id }

      it 'fails validation' do
        record = ParticipantPick.new
        record.draft_participant = dp2
        record.cube_card_id = cube_card.id
        expect(record.valid?).to eq false
        expect(record.errors[:cube_card_id]).to include 'Card Is Not Available'
      end
    end

    context "when only the comment of an existing pick changes" do
      let!(:cube_card) { create :cube_card, cube_id: cube.id }
      let!(:pick) { create :participant_pick, draft_participant_id: dp1.id, cube_card_id: cube_card.id }

      it "does not re-check availability" do
        expect(pick).not_to receive(:availability)

        expect(pick.update(comment: "nice")).to eq true
      end
    end

    context "when the drafter belongs to another draft" do
      let(:pick) { create :participant_pick, draft_participant: dp1, cube_card_id: nil }

      it "cannot be moved to them" do
        outsider = create :draft_participant

        expect(pick.update(draft_participant: outsider)).to eq false
        expect(pick.errors[:draft_participant]).to include "is not in this draft"
      end
    end

    context "when card has not been picked" do
      let!(:cube_card) { create :cube_card, cube_id: cube.id }

      it "passes validation" do
        record = ParticipantPick.new
        record.draft_participant = dp2
        record.cube_card_id = cube_card.id
        expect(record.valid?).to eq true
      end
    end

    context "when no cube card is present" do
      it "passes validation" do
        record = ParticipantPick.new
        record.draft_participant = dp2
        record.cube_card_id = nil
        expect(record.valid?).to eq true
      end
    end
  end

  describe "draft_id" do
    let(:cube_card) { create :cube_card, cube: cube }
    let!(:pick) { create :participant_pick, draft_participant: dp1, cube_card_id: cube_card.id, pick_number: 1 }

    it "defaults to the drafter's draft" do
      expect(pick.reload.draft_id).to eq draft.id
    end

    # The database backstops, bypassing validations
    it "allows a card only once per draft" do
      other = create :participant_pick, draft_participant: dp2, cube_card_id: nil, pick_number: 2

      expect { other.update_column(:cube_card_id, cube_card.id) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "allows a pick number only once per draft" do
      expect {
        create :participant_pick, draft_participant: dp2, cube_card_id: nil, pick_number: 1
      }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "allows the same pick number in another draft" do
      expect { create :participant_pick, cube_card_id: nil, pick_number: 1 }.not_to raise_error
    end
  end

  describe "#enqueue_auto_pick_job" do
    let!(:participant_pick) { create :participant_pick, draft_participant: dp1, cube_card: nil }

    it "enqueues the job 1 minute after the delay amount" do
      expect(PickNextQueuedPickJob).to receive(:set).with(wait: 3660).and_call_original
      participant_pick.enqueue_auto_pick_job
    end
  end
end
