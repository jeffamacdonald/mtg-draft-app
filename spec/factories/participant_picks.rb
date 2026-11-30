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
FactoryBot.define do
  factory :participant_pick do
    transient do
      draft_participant { create :draft_participant }
      cube_card { create :cube_card }
    end
    draft_participant_id { draft_participant.id }
    draft_id { DraftParticipant.find(draft_participant_id).draft_id }
    cube_card_id { cube_card&.id }
    sequence(:pick_number) { |n| n }
    round { 1 }

    # Mirror what Draft#record_pick! does when the app fills or skips a pick
    after(:create) do |pick|
      pick.draft.record_pick!(pick) if pick.cube_card_id.present? || pick.skipped?
    end
  end
end
