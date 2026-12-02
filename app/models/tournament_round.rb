# == Schema Information
#
# Table name: tournament_rounds
#
#  id            :uuid             not null, primary key
#  number        :integer          not null
#  stage         :string           not null
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#  tournament_id :uuid             not null
#
# Indexes
#
#  index_tournament_rounds_on_tournament_id             (tournament_id)
#  index_tournament_rounds_on_tournament_id_and_number  (tournament_id,number) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (tournament_id => tournaments.id)
#
class TournamentRound < ApplicationRecord
  belongs_to :tournament
  has_many :tournament_matches, dependent: :destroy

  enum :stage, { swiss: "swiss", elimination: "elimination" }

  validates :number, uniqueness: { scope: :tournament_id }

  def complete?
    tournament_matches.where(reported_at: nil).none?
  end
end
