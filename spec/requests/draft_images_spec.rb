require 'rails_helper'

RSpec.describe "Draft images", type: :request do
  let(:draft) { create :draft, status: DraftStatus.active }
  let(:drafter) { create :draft_participant, draft: }
  let(:pick) { create :participant_pick, draft_participant: drafter, cube_card: nil }
  let(:png) { upload("\x89PNG\r\n\x1A\n".b + "data", "a.png", "image/png") }

  def upload(content, name, type)
    file = Tempfile.new([ "upload", File.extname(name) ], binmode: true)
    file.write(content)
    file.rewind
    Rack::Test::UploadedFile.new(file.path, type, true, original_filename: name)
  end

  def add(file)
    post draft_draft_images_path(draft), params: { participant_pick_id: pick.id, file: }
  end

  context "as a participant" do
    before { sign_in drafter.user }

    it "adds, serves and deletes an image" do
      add(png)
      expect(response).to have_http_status(:created)
      image = draft.draft_images.sole

      get draft_image_path(image)
      expect(response.media_type).to eq "image/png"
      expect(response.headers["Cache-Control"]).to include("max-age=#{1.year.to_i}", "private")

      delete draft_image_path(image)
      expect(response).to have_http_status(:ok)
      expect(DraftImage.count).to eq 0
    end

    it "rejects a file that is not an image, whatever it claims to be" do
      add(upload("<svg xmlns='http://www.w3.org/2000/svg'></svg>", "a.png", "image/png"))

      expect(response).to have_http_status(:unprocessable_entity)
      expect(DraftImage.count).to eq 0
    end

    it "rejects an oversized image" do
      add(upload("\x89PNG\r\n\x1A\n".b + ("0" * DraftImage::MAX_BYTES), "a.png", "image/png"))

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "rejects an image beyond the per-draft limit" do
      DraftImage::MAX_PER_DRAFT.times { draft.draft_images.create!(participant_pick: pick) }
      add(png)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(DraftImage.count).to eq DraftImage::MAX_PER_DRAFT
    end

    it "rejects images once the draft is completed" do
      draft.completed!
      add(png)

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "moves and resizes an image, but only onto a pick in the same draft" do
      add(png)
      image = draft.draft_images.sole
      other_pick = create :participant_pick, draft_participant: drafter, cube_card: nil, round: 2
      placement = { participant_pick_id: other_pick.id, offset_x: -5, offset_y: 12, width: 300 }

      patch draft_image_path(image), params: placement, as: :json
      expect(response).to have_http_status(:ok)
      expect(image.reload).to have_attributes(placement)

      patch draft_image_path(image), params: placement.merge(width: 5), as: :json
      expect(response).to have_http_status(:unprocessable_entity)

      foreign_pick = create :participant_pick, cube_card: nil
      expect do
        patch draft_image_path(image), params: placement.merge(participant_pick_id: foreign_pick.id), as: :json
      end.to raise_error(ActiveRecord::RecordNotFound)
      expect(image.reload).to have_attributes(placement)
    end

    it "purges images and their files" do
      original_adapter = ActiveJob::Base.queue_adapter
      ActiveJob::Base.queue_adapter = :test # have_enqueued_job needs the test adapter (config uses sidekiq)
      add(png)
      blob = draft.draft_images.sole.file.blob

      expect { PurgeDraftImagesJob.perform_now(draft) }.to change(DraftImage, :count).to(0)
        .and have_enqueued_job(ActiveStorage::PurgeJob).with(blob)
    ensure
      ActiveJob::Base.queue_adapter = original_adapter
    end
  end

  it "forbids someone who is not in the draft" do
    sign_in create(:user)
    add(png)

    expect(response).to have_http_status(:forbidden)
    expect(DraftImage.count).to eq 0
  end
end
