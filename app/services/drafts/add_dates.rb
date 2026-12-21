# frozen_string_literal: true

module Drafts
  # Adds every date from start_date to end_date that falls on one of the given weekdays (0 = Sunday).
  # Dates the draft already has are skipped. Returns the number of dates added.
  class AddDates
    MAX_DAYS = 120

    class Invalid < StandardError; end

    def self.call(draft:, start_date:, end_date:, weekdays:)
      new(draft:, start_date:, end_date:, weekdays:).call
    end

    def initialize(draft:, start_date:, end_date:, weekdays:)
      @draft = draft
      @start_date = start_date
      @end_date = end_date
      @weekdays = weekdays
    end

    def call
      raise Invalid, "Choose a valid start date." unless start_date
      raise Invalid, "The end date can't be before the start date." if end_date < start_date
      raise Invalid, "Choose a range of #{MAX_DAYS} days or fewer." if (end_date - start_date) >= MAX_DAYS

      existing = draft.draft_dates.pluck(:date)
      new_dates = (start_date..end_date).select { |d| weekdays.include?(d.wday) } - existing
      new_dates.each { |d| draft.draft_dates.create!(date: d) }
      new_dates.size
    end

    private

    attr_reader :draft, :start_date, :weekdays

    def end_date
      @end_date || start_date
    end
  end
end
