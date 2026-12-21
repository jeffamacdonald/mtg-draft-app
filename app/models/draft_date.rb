# A candidate day for playing a pending draft's games.
# == Schema Information
#
# Table name: draft_dates
#
#  id         :uuid             not null, primary key
#  date       :date             not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  draft_id   :uuid             not null
#
# Indexes
#
#  index_draft_dates_on_draft_id           (draft_id)
#  index_draft_dates_on_draft_id_and_date  (draft_id,date) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (draft_id => drafts.id)
#
class DraftDate < ApplicationRecord
  belongs_to :draft
  has_many :responses, class_name: "DraftDateResponse", dependent: :destroy

  validates :date, presence: true, uniqueness: { scope: :draft_id }

  scope :upcoming_first, -> { order(:date) }

  def count_for(response)
    responses.count { |r| r.response == response }
  end
end
