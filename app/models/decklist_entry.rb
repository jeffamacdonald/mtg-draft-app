# == Schema Information
#
# Table name: decklist_entries
#
#  id           :uuid             not null, primary key
#  column       :integer          default(0), not null
#  position     :integer          default(0), not null
#  zone         :string           not null
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#  cube_card_id :uuid             not null
#  decklist_id  :uuid             not null
#
# Indexes
#
#  index_decklist_entries_on_cube_card_id                  (cube_card_id)
#  index_decklist_entries_on_decklist_id                   (decklist_id)
#  index_decklist_entries_on_decklist_id_and_cube_card_id  (decklist_id,cube_card_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (cube_card_id => cube_cards.id)
#  fk_rails_...  (decklist_id => decklists.id)
#
class DecklistEntry < ApplicationRecord
  ZONES = %w[main side].freeze

  belongs_to :decklist
  belongs_to :cube_card

  validates :zone, inclusion: { in: ZONES }
  validates :column, :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :cube_card_id, uniqueness: { scope: :decklist_id }
end
