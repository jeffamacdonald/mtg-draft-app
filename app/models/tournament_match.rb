# == Schema Information
#
# Table name: tournament_matches
#
#  id                  :uuid             not null, primary key
#  draws               :integer          default(0), not null
#  player1_wins        :integer          default(0), not null
#  player2_wins        :integer          default(0), not null
#  position            :integer
#  reported_at         :datetime
#  created_at          :datetime         not null
#  updated_at          :datetime         not null
#  player1_id          :uuid             not null
#  player2_id          :uuid
#  tournament_round_id :uuid             not null
#
# Indexes
#
#  index_tournament_matches_on_player1_id           (player1_id)
#  index_tournament_matches_on_player2_id           (player2_id)
#  index_tournament_matches_on_tournament_round_id  (tournament_round_id)
#
# Foreign Keys
#
#  fk_rails_...  (player1_id => tournament_players.id)
#  fk_rails_...  (player2_id => tournament_players.id)
#  fk_rails_...  (tournament_round_id => tournament_rounds.id)
#
class TournamentMatch < ApplicationRecord
  belongs_to :tournament_round
  belongs_to :player1, class_name: "TournamentPlayer"
  belongs_to :player2, class_name: "TournamentPlayer", optional: true

  def bye?
    player2_id.nil?
  end

  # The player with more game wins, or nil for a draw or an unreported match
  def winner
    return unless reported?
    return player1 if player1_wins > player2_wins
    player2 if player2_wins > player1_wins
  end

  def reported?
    reported_at.present?
  end
end
