# == Schema Information
#
# Table name: leagues
#
#  id             :uuid             not null, primary key
#  counted_drafts :integer
#  name           :string           not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#
# Indexes
#
#  index_leagues_on_name  (name) UNIQUE
#
class League < ApplicationRecord
  has_many :drafts, dependent: :nullify

  validates :name, presence: true, uniqueness: { case_sensitive: false }
  validates :counted_drafts, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
end
