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
FactoryBot.define do
  factory :tournament do
    draft { association :draft, status: DraftStatus.completed }
    kind { "swiss" }
    swiss_rounds { 3 }
  end

  factory :tournament_player do
    tournament
    draft_participant { association :draft_participant, draft: tournament.draft }
  end

  factory :tournament_round do
    tournament
    sequence(:number)
    stage { "swiss" }
  end

  factory :tournament_match do
    tournament_round
    player1 { association :tournament_player, tournament: tournament_round.tournament }
    player2 { association :tournament_player, tournament: tournament_round.tournament }
  end
end
