# A user's availability ("yes", "maybe" for if need be, or "no") for a draft date.
# == Schema Information
#
# Table name: draft_date_responses
#
#  id            :uuid             not null, primary key
#  response      :string           not null
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#  draft_date_id :uuid             not null
#  user_id       :uuid             not null
#
# Indexes
#
#  index_draft_date_responses_on_draft_date_id              (draft_date_id)
#  index_draft_date_responses_on_draft_date_id_and_user_id  (draft_date_id,user_id) UNIQUE
#  index_draft_date_responses_on_user_id                    (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (draft_date_id => draft_dates.id)
#  fk_rails_...  (user_id => users.id)
#
class DraftDateResponse < ApplicationRecord
  RESPONSES = %w[yes maybe no].freeze

  belongs_to :draft_date
  belongs_to :user

  validates :response, inclusion: { in: RESPONSES }
  validates :user_id, uniqueness: { scope: :draft_date_id }
end
