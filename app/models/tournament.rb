# == Schema Information
#
# Table name: tournaments
#
#  id           :uuid             not null, primary key
#  cut_size     :integer
#  kind         :string           not null
#  status       :string           default("active"), not null
#  swiss_rounds :integer
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#  draft_id     :uuid             not null
#
# Indexes
#
#  index_tournaments_on_draft_id  (draft_id) UNIQUE
#  index_tournaments_on_status    (status)
#
# Foreign Keys
#
#  fk_rails_...  (draft_id => drafts.id)
#
class Tournament < ApplicationRecord
  belongs_to :draft
  has_many :tournament_players, dependent: :destroy
  has_many :tournament_rounds, -> { order(:number) }, dependent: :destroy

  enum :kind, { swiss: "swiss", single_elimination: "single_elimination", hybrid: "hybrid" }
  enum :status, { active: "active", completed: "completed" }

  validates :draft_id, uniqueness: true
  validates :swiss_rounds, numericality: { only_integer: true, greater_than: 0 }, if: -> { swiss? || hybrid? }
  validates :cut_size, numericality: { only_integer: true, greater_than: 1 }, if: :hybrid?
end
