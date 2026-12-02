class PickListComponent < ViewComponent::Base
  attr_reader :draft, :context, :font_size, :style

  STYLES = [ [ "Classic", "classic" ], [ "Modern", "modern" ], [ "Boring", "boring" ] ].freeze

  def self.font_size(pick_list_size)
    pick_list_size.presence || "lg-text"
  end

  def initialize(draft:, context:)
    @draft = draft
    @context = context
    user = context.draft_participant&.user
    @font_size = self.class.font_size(user&.pick_list_size)
    @style = user&.pick_list_style || "classic"
  end

  def grouped_picks_by_round
    # Use already loaded participant_picks to avoid additional queries
    @grouped_picks_by_round ||= draft.participant_picks
      .sort_by(&:pick_number)
      .group_by(&:round)
  end

  def ordered_participants
    @ordered_participants ||= draft.draft_participants.sort_by(&:draft_position)
  end
end
