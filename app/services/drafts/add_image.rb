# frozen_string_literal: true

module Drafts
  # Attaches an uploaded image to a pick cell and shows it to everyone viewing the draft.
  class AddImage
    # The message is shown to the uploader
    class Rejected < StandardError; end

    def self.call(draft:, participant_pick:, file:)
      new(draft:, participant_pick:, file:).call
    end

    def initialize(draft:, participant_pick:, file:)
      @draft = draft
      @participant_pick = participant_pick
      @file = file
    end

    def call
      raise Rejected, "No image was provided." unless file.respond_to?(:tempfile)
      raise Rejected, "Images must be 3 MB or smaller." if file.size > DraftImage::MAX_BYTES
      raise Rejected, "Only PNG, JPEG, GIF and WebP images are allowed." unless DraftImage::CONTENT_TYPES.include?(content_type)

      image = create_image
      Turbo::StreamsChannel.broadcast_append_to(
        draft, target: "draft_#{draft.id}_images",
        content: ApplicationController.render(DraftImageComponent.new(image), layout: false)
      )
      image
    end

    private

    attr_reader :draft, :participant_pick, :file

    # Read from the file's own bytes; the browser's claimed type and filename are not trusted
    def content_type
      @content_type ||= Marcel::MimeType.for(Pathname.new(file.tempfile.path))
    end

    # Under the draft's row lock, so an image can't slip in as the draft completes
    def create_image
      draft.with_lock do
        raise Rejected, "Images can only be added while the draft is active." unless draft.active?
        if draft.draft_images.count >= DraftImage::MAX_PER_DRAFT
          raise Rejected, "This draft already has #{DraftImage::MAX_PER_DRAFT} images. Delete one to add another."
        end

        image = draft.draft_images.new(participant_pick:)
        image.file.attach(io: file.tempfile, filename: file.original_filename, content_type:, identify: false)
        image.save!
        image
      end
    end
  end
end
