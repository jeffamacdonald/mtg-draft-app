# == Schema Information
#
# Table name: tournaments
#
#  id                  :uuid             not null, primary key
#  championship        :boolean          default(FALSE), not null
#  cut_size            :integer
#  kind                :string           not null
#  round_clock_ends_at :datetime
#  status              :string           default("active"), not null
#  swiss_rounds        :integer
#  created_at          :datetime         not null
#  updated_at          :datetime         not null
#  draft_id            :uuid             not null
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

  scope :championships, -> { where(championship: true) }

  validates :draft_id, uniqueness: true
  validate :championship_in_league_without_one, if: :championship?
  validates :swiss_rounds, numericality: { only_integer: true, greater_than: 0 }, if: -> { swiss? || hybrid? }
  validates :cut_size, numericality: { only_integer: true, greater_than: 1 }, if: :hybrid?

  private

  def championship_in_league_without_one
    return errors.add(:base, "A championship needs a draft in a league") unless draft&.league

    other_championships = Tournament.championships.joins(:draft).where(drafts: { league_id: draft.league_id }).where.not(id:)
    errors.add(:base, "This league already has a championship") if other_championships.exists?
  end
end
