# frozen_string_literal: true

module Drafts
  # Saves where an image was dragged or resized to and shows it to everyone viewing the draft.
  class MoveImage
    def self.call(draft_image:, participant_pick:, offset_x:, offset_y:, width:)
      new(draft_image:, participant_pick:, offset_x:, offset_y:, width:).call
    end

    def initialize(draft_image:, participant_pick:, offset_x:, offset_y:, width:)
      @draft_image = draft_image
      @attributes = { participant_pick:, offset_x:, offset_y:, width: }
    end

    def call
      draft_image.update!(attributes)
      Turbo::StreamsChannel.broadcast_replace_to(
        draft_image.draft, target: "draft_image_#{draft_image.id}",
        content: ApplicationController.render(DraftImageComponent.new(draft_image), layout: false)
      )
    end

    private

    attr_reader :draft_image, :attributes
  end
end
