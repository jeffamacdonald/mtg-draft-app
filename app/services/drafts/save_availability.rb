# frozen_string_literal: true

module Drafts
  # Saves a user's availability answers for a draft's dates.
  # responses maps DraftDate ids to "yes", "maybe" or "no"; unknown ids and values are ignored.
  class SaveAvailability
    def self.call(draft:, user:, responses:)
      new(draft:, user:, responses:).call
    end

    def initialize(draft:, user:, responses:)
      @draft = draft
      @user = user
      @responses = responses
    end

    def call
      ActiveRecord::Base.transaction do
        draft.draft_dates.where(id: responses.keys).each do |draft_date|
          answer = responses[draft_date.id]
          next unless DraftDateResponse::RESPONSES.include?(answer)

          record = draft_date.responses.find_or_initialize_by(user:)
          record.update!(response: answer)
        end
      end
    end

    private

    attr_reader :draft, :user, :responses
  end
end
