# frozen_string_literal: true

# Charts for the cards in a pool or a main deck, built from plain HTML and CSS.
class DecklistMetricsComponent < ViewComponent::Base
  COLOR_NAMES = { "W" => "White", "U" => "Blue", "B" => "Black", "R" => "Red", "G" => "Green" }.freeze
  BAR_COLORS = {
    "W" => "#e8e2b8", "U" => "#2f7fc1", "B" => "#4a3f3a", "R" => "#d3202a", "G" => "#1f8a4c",
    "Colorless" => "#b8bcc0", "Multicolor" => "#c9a227", "Land" => "#8b6b3f"
  }.freeze
  SCOPES = { "pool" => "Pool", "main" => "Main deck" }.freeze
  CURVE_HEIGHT = 80

  attr_reader :metrics, :scope, :draft_participant

  def initialize(metrics:, scope:, draft_participant:)
    @metrics = metrics
    @scope = scope
    @draft_participant = draft_participant
  end

  def scope_url(scope)
    helpers.metrics_draft_participant_decklist_path(draft_participant, scope:)
  end

  def curve_labels
    (0..Decklists::Metrics::LAST_CMC).map { |cmc| cmc == Decklists::Metrics::LAST_CMC ? "#{cmc}+" : cmc.to_s }
  end

  def curve_height(count)
    max = metrics.curve.map { |column| column[:creature] + column[:other] }.max
    max.zero? ? 0 : (count * CURVE_HEIGHT.to_f / max).round
  end

  def percent(count, counts)
    max = counts.values.max.to_i
    max.zero? ? 0 : (count * 100.0 / max).round
  end

  def color_label(key)
    COLOR_NAMES.fetch(key, key)
  end

  def bar_color(key)
    BAR_COLORS.fetch(key, "#8b6b3f")
  end
end
