# == Schema Information
#
# Table name: decklist_entries
#
#  id           :uuid             not null, primary key
#  column       :integer          default(0), not null
#  position     :integer          default(0), not null
#  source       :string           default("placed"), not null
#  zone         :string           not null
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#  card_id      :uuid
#  cube_card_id :uuid
#  decklist_id  :uuid             not null
#
# Indexes
#
#  index_decklist_entries_on_card_id                       (card_id)
#  index_decklist_entries_on_cube_card_id                  (cube_card_id)
#  index_decklist_entries_on_decklist_id                   (decklist_id)
#  index_decklist_entries_on_decklist_id_and_cube_card_id  (decklist_id,cube_card_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (card_id => cards.id)
#  fk_rails_...  (cube_card_id => cube_cards.id)
#  fk_rails_...  (decklist_id => decklists.id)
#
class DecklistEntry < ApplicationRecord
  ZONES = %w[main side].freeze
  # "placed" only records where a pool or queued card sits; "added" means the card is on the
  # list because the user added it (a cube card nobody has picked yet, or a basic land).
  SOURCES = %w[placed added].freeze

  belongs_to :decklist
  belongs_to :cube_card, optional: true
  # Basic lands are not cube cards, so they point at a card directly
  belongs_to :card, optional: true

  validates :zone, inclusion: { in: ZONES }
  validates :source, inclusion: { in: SOURCES }
  validates :column, :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :cube_card_id, uniqueness: { scope: :decklist_id }, allow_nil: true
  validate :cube_card_xor_card

  scope :added, -> { where(source: "added") }

  # A basic land entry is rendered as the card itself
  def image_url
    card.default_image
  end

  def name
    card.name
  end

  private

  def cube_card_xor_card
    errors.add(:base, "must have a cube card or a card, not both") unless cube_card_id.present? ^ card_id.present?
  end
end
