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
#  surrogate_id         :uuid
#  tournament_id        :uuid             not null
#
# Indexes
#
#  idx_on_tournament_id_draft_participant_id_f545ae2e5b  (tournament_id,draft_participant_id) UNIQUE
#  index_tournament_players_on_draft_participant_id      (draft_participant_id)
#  index_tournament_players_on_surrogate_id              (surrogate_id)
#  index_tournament_players_on_tournament_id             (tournament_id)
#
# Foreign Keys
#
#  fk_rails_...  (draft_participant_id => draft_participants.id)
#  fk_rails_...  (surrogate_id => users.id)
#  fk_rails_...  (tournament_id => tournaments.id)
#
class TournamentPlayer < ApplicationRecord
  belongs_to :tournament
  belongs_to :draft_participant
  # A user piloting the drafter's deck in their place
  belongs_to :surrogate, class_name: "User", optional: true

  validates :draft_participant_id, uniqueness: { scope: :tournament_id }

  scope :active, -> { where(dropped: false) }

  # The user who plays this deck
  def pilot
    surrogate || draft_participant.user
  end

  def display_name
    surrogate ? surrogate.username : draft_participant.display_name
  end

  def user_ids
    [ draft_participant.user_id, surrogate_id ].compact
  end
end
