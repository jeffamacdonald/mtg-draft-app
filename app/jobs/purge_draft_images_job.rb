class PurgeDraftImagesJob < ApplicationJob
  queue_as :default

  def perform(draft)
    draft.draft_images.find_each { |draft_image| Drafts::RemoveImage.call(draft_image:) }
  end
end
