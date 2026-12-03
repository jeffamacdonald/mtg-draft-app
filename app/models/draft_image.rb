# An image floating over a draft's pick list, positioned relative to the cell of its pick
# == Schema Information
#
# Table name: draft_images
#
#  id                  :bigint           not null, primary key
#  offset_x            :integer          default(0), not null
#  offset_y            :integer          default(0), not null
#  width               :integer          default(240), not null
#  created_at          :datetime         not null
#  updated_at          :datetime         not null
#  draft_id            :uuid             not null
#  participant_pick_id :uuid             not null
#
# Indexes
#
#  index_draft_images_on_draft_id             (draft_id)
#  index_draft_images_on_participant_pick_id  (participant_pick_id)
#
# Foreign Keys
#
#  fk_rails_...  (draft_id => drafts.id)
#  fk_rails_...  (participant_pick_id => participant_picks.id)
#
class DraftImage < ApplicationRecord
  CONTENT_TYPES = %w[image/png image/jpeg image/gif image/webp].freeze
  MAX_BYTES = 3.megabytes
  MAX_PER_DRAFT = 20

  belongs_to :draft
  belongs_to :participant_pick

  has_one_attached :file

  WIDTHS = (40..1600)
  MAX_OFFSET = 5000

  validates :offset_x, :offset_y, numericality: { only_integer: true, in: -MAX_OFFSET..MAX_OFFSET }
  validates :width, numericality: { only_integer: true, in: WIDTHS }
end
