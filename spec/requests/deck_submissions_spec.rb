require "rails_helper"

RSpec.describe DeckSubmissionsController, type: :request do
  let(:draft) { create(:draft, status: DraftStatus.completed) }
  let(:user) { create(:user) }
  let(:draft_participant) { create(:draft_participant, draft:, user:) }

  before { sign_in user }

  it "shows the submit button, disabled until the main deck has 40 cards" do
    get picks_draft_participant_path(draft_participant)

    expect(response.body).to include("Submit decklist")
    expect(response.body).to match(/<button[^>]*disabled[^>]*>Submit decklist/)
  end

  it "hides the button until the draft is complete" do
    draft.update!(status: DraftStatus.active)

    get picks_draft_participant_path(draft_participant)

    expect(response.body).not_to include("Submit decklist")
  end

  it "explains why a submission was refused" do
    post draft_participant_deck_submission_path(draft_participant)

    expect(response).to redirect_to(picks_draft_participant_path(draft_participant))
    follow_redirect!
    expect(response.body).to include("at least 40 cards")
  end

  describe "the submitted list on the picks page" do
    let(:submission) { DeckSubmission.create!(draft_participant:, submitted_by: user) }

    before do
      forest = create(:card, name: "Forest", cmc: 0)
      3.times { |i| submission.entries.create!(card: forest, zone: "main", position: i) }
      submission.entries.create!(cube_card: create(:cube_card, cube: draft.cube, card: create(:card, name: "Giant Growth", cmc: 1)), zone: "main", position: 3)
      submission.entries.create!(cube_card: create(:cube_card, cube: draft.cube, card: create(:card, name: "Hidden Sideboard Card")), zone: "side", position: 0)
    end

    it "shows the main deck as text with a count for repeated cards" do
      get picks_draft_participant_path(draft_participant)

      expect(response.body).to include("Submitted Decklist (4)")
      expect(response.body).to include("Giant Growth")
      expect(response.body).to include("×3")
      expect(response.body).to include("data-card-preview-src-value")
      expect(response.body).not_to include("Hidden Sideboard Card")
    end

    it "is only shown to the submitter" do
      sign_out user
      sign_in create(:user)

      get picks_draft_participant_path(draft_participant)

      expect(response.body).not_to include("Submitted Decklist")
    end
  end
end
