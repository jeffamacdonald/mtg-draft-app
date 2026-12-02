# frozen_string_literal: true

# Swiss standings, with a drop button per remaining player while drops are allowed.
class TournamentStandingsComponent < ViewComponent::Base
  def initialize(rows:, droppable: false)
    @rows = rows
    @droppable = droppable
  end

  private

  attr_reader :rows, :droppable

  def percentage(value)
    helpers.number_to_percentage(value * 100, precision: 1)
  end
end
