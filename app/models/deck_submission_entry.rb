# == Schema Information
#
# Table name: deck_submission_entries
#
#  id                 :uuid             not null, primary key
#  position           :integer          default(0), not null
#  zone               :string           not null
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#  card_id            :uuid
#  cube_card_id       :uuid
#  deck_submission_id :uuid             not null
#
# Indexes
#
#  index_deck_submission_entries_on_card_id             (card_id)
#  index_deck_submission_entries_on_cube_card_id        (cube_card_id)
#  index_deck_submission_entries_on_deck_submission_id  (deck_submission_id)
#
# Foreign Keys
#
#  fk_rails_...  (card_id => cards.id)
#  fk_rails_...  (cube_card_id => cube_cards.id)
#  fk_rails_...  (deck_submission_id => deck_submissions.id)
#
class DeckSubmissionEntry < ApplicationRecord
  belongs_to :deck_submission
  belongs_to :cube_card, optional: true
  # Basic lands are not cube cards, so they point at a card directly
  belongs_to :card, optional: true

  validates :zone, inclusion: { in: DecklistEntry::ZONES }
  validate :cube_card_xor_card

  # A submitted card is rendered like a cube card: by name, with its image on hover
  def name
    (cube_card&.card || card).name
  end

  def image_url
    cube_card ? cube_card.image_url : card.default_image
  end

  def cmc
    cube_card ? cube_card.custom_cmc : card.cmc
  end

  private

  def cube_card_xor_card
    errors.add(:base, "must have a cube card or a card, not both") unless cube_card_id.present? ^ card_id.present?
  end
end
