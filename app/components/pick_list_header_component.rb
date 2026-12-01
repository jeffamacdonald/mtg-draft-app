# The pick list's row of drafter names, highlighting who is on the clock
class PickListHeaderComponent < ViewComponent::Base
  attr_reader :draft, :participants, :active_participant, :font_size

  def initialize(draft:, participants:, active_participant:, font_size:)
    @draft = draft
    @participants = participants
    @active_participant = active_participant
    @font_size = font_size
  end

  def active_participant_class(participant)
    "is-active" if active_participant == participant
  end
end
