# frozen_string_literal: true

module Drafts
  # Deletes an image (and its file) and removes it from everyone's pick list.
  class RemoveImage
    def self.call(draft_image:)
      new(draft_image:).call
    end

    def initialize(draft_image:)
      @draft_image = draft_image
    end

    def call
      draft_image.destroy!
      Turbo::StreamsChannel.broadcast_remove_to(draft_image.draft, target: "draft_image_#{draft_image.id}")
    end

    private

    attr_reader :draft_image
  end
end
