# == Schema Information
#
# Table name: tournament_players
#
#  id                   :uuid             not null, primary key
#  dropped              :boolean          default(FALSE), not null
#  seed                 :integer
#  created_at           :datetime         not null
#  updated_at           :datetime         not null
#  draft_participant_id :uuid             not null
#  tournament_id        :uuid             not null
#
# Indexes
#
#  idx_on_tournament_id_draft_participant_id_f545ae2e5b  (tournament_id,draft_participant_id) UNIQUE
#  index_tournament_players_on_draft_participant_id      (draft_participant_id)
#  index_tournament_players_on_tournament_id             (tournament_id)
#
# Foreign Keys
#
#  fk_rails_...  (draft_participant_id => draft_participants.id)
#  fk_rails_...  (tournament_id => tournaments.id)
#
class TournamentPlayer < ApplicationRecord
  belongs_to :tournament
  belongs_to :draft_participant

  validates :draft_participant_id, uniqueness: { scope: :tournament_id }

  scope :active, -> { where(dropped: false) }
end
