# A frozen copy of a decklist, handed in once the draft is complete.
# == Schema Information
#
# Table name: deck_submissions
#
#  id                   :uuid             not null, primary key
#  created_at           :datetime         not null
#  updated_at           :datetime         not null
#  draft_participant_id :uuid             not null
#  submitted_by_id      :uuid             not null
#
# Indexes
#
#  index_deck_submissions_on_draft_participant_id  (draft_participant_id) UNIQUE
#  index_deck_submissions_on_submitted_by_id       (submitted_by_id)
#
# Foreign Keys
#
#  fk_rails_...  (draft_participant_id => draft_participants.id)
#  fk_rails_...  (submitted_by_id => users.id)
#
class DeckSubmission < ApplicationRecord
  belongs_to :draft_participant
  belongs_to :submitted_by, class_name: "User"
  has_many :entries, class_name: "DeckSubmissionEntry", dependent: :destroy

  validates :draft_participant_id, uniqueness: true
end
