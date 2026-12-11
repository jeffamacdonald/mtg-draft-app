# == Schema Information
#
# Table name: decklists
#
#  id                   :uuid             not null, primary key
#  created_at           :datetime         not null
#  updated_at           :datetime         not null
#  draft_participant_id :uuid             not null
#  user_id              :uuid             not null
#
# Indexes
#
#  index_decklists_on_draft_participant_id              (draft_participant_id)
#  index_decklists_on_draft_participant_id_and_user_id  (draft_participant_id,user_id) UNIQUE
#  index_decklists_on_user_id                           (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (draft_participant_id => draft_participants.id)
#  fk_rails_...  (user_id => users.id)
#
class Decklist < ApplicationRecord
  belongs_to :draft_participant
  belongs_to :user
  has_many :entries, class_name: "DecklistEntry", dependent: :destroy

  validates :user_id, uniqueness: { scope: :draft_participant_id }
end
