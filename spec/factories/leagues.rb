# == Schema Information
#
# Table name: leagues
#
#  id             :uuid             not null, primary key
#  counted_drafts :integer
#  name           :string           not null
#  status         :string           default("active"), not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#
# Indexes
#
#  index_leagues_on_name  (name) UNIQUE
#
FactoryBot.define do
  factory :league do
    sequence(:name) { |n| "league#{n}" }
  end
end
