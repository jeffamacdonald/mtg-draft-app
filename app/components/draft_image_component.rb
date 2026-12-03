class DraftImageComponent < ViewComponent::Base
  attr_reader :draft_image

  def initialize(draft_image)
    @draft_image = draft_image
  end
end
