require 'rails_helper'

RSpec.describe DraftParticipantsController, type: :request do
  describe 'GET #new' do
    let(:draft) { create(:draft, status: DraftStatus.joinable) }
    let(:user) { create(:user) }

    before do
      sign_in user
    end

    it 'returns a successful response' do
      get new_draft_participant_path(draft_id: draft.id)
      expect(response).to be_successful
    end
  end

  describe 'POST #create' do
    let(:draft) { create(:draft, status: DraftStatus.joinable) }
    let(:user) { create(:user) }
    let(:valid_params) do
      {
        draft_participant: {
          draft_id: draft.id,
          display_name: 'Participant 1'
        }
      }
    end

    before do
      sign_in user
    end

    context 'with valid parameters' do
      it 'creates a new draft participant' do
        expect {
          post draft_participants_path, params: valid_params
        }.to change { DraftParticipant.count }.by(1)
      end

      it 'redirects to the draft show page' do
        post draft_participants_path, params: valid_params
        expect(response).to redirect_to(draft_path(draft))
      end
    end

    it 'joins as the signed-in user, whatever user id is sent' do
      other = create(:user)
      valid_params[:draft_participant][:user_id] = other.id

      post draft_participants_path, params: valid_params

      expect(draft.users).to contain_exactly(user)
    end

    [ DraftStatus.pending, DraftStatus.active, DraftStatus.completed ].each do |status|
      it "does not let anyone join a draft that is #{status}" do
        draft.update!(status:)

        expect { post draft_participants_path, params: valid_params }.not_to change(DraftParticipant, :count)
        expect(response).to redirect_to(draft_path(draft))
        expect(flash[:error]).to include("isn't open for joining")
      end
    end
  end

  describe 'GET #edit' do
    let(:draft) { create(:draft) }
    let(:user) { create(:user) }
    let(:draft_participant) { create(:draft_participant, draft: draft, user: user) }

    before do
      sign_in user
    end

    it 'returns a successful response' do
      get edit_draft_participant_path(draft_participant)
      expect(response).to be_successful
    end
  end

  describe 'PATCH #update' do
    let(:draft) { create(:draft) }
    let(:user) { create(:user) }
    let(:draft_participant) { create(:draft_participant, draft: draft, user: user) }

    before do
      sign_in user
    end

    it 'returns a successful response' do
      patch draft_participant_path(draft_participant), params: {draft_participant: {display_name: "new", queue_active: true, queue_minute_delay: 60}}
      expect(response).to redirect_to(draft_path(draft))
      expect(draft_participant.reload.display_name).to eq "new"
    end
  end

  describe "managing another drafter's settings" do
    let(:draft) { create(:draft) }
    let(:other_participant) { create(:draft_participant, draft: draft, display_name: "original") }

    before do
      sign_in create(:user)
    end

    it 'does not show the settings page' do
      get edit_draft_participant_path(other_participant)

      expect(response).to redirect_to(draft_path(draft))
      expect(flash[:error]).to include('your own drafter')
    end

    it 'does not update the settings' do
      patch draft_participant_path(other_participant), params: { draft_participant: { display_name: 'new' } }

      expect(response).to redirect_to(draft_path(draft))
      expect(other_participant.reload.display_name).to eq 'original'
    end
  end

  describe 'DELETE #destroy' do
    let(:draft) { create(:draft, status: DraftStatus.pending) }
    let!(:draft_participant) { create(:draft_participant, draft:) }

    context 'as the draft owner' do
      before { sign_in draft.owner }

      it 'shows a remove button with a confirmation on the pending draft page' do
        get draft_path(draft)

        form = response.parsed_body.at_css("form[action='#{draft_participant_path(draft_participant)}']")
        expect(form['data-turbo-confirm']).to include(draft_participant.display_name)
      end

      it 'removes the participant and updates the count' do
        expect { delete draft_participant_path(draft_participant) }
          .to change { draft.reload.participants_count }.by(-1)

        expect(DraftParticipant.exists?(draft_participant.id)).to be false
        expect(response).to redirect_to(draft_path(draft))
      end

      it 'removes a participant while the draft is open for joining' do
        draft.update!(status: DraftStatus.joinable)

        expect { delete draft_participant_path(draft_participant) }.to change(DraftParticipant, :count).by(-1)
      end

      it 'removes their queue, decklists and surrogate links in both directions' do
        other = create(:draft_participant, draft:)
        create(:queued_pick, draft_participant:)
        Decklist.create!(draft_participant:, user: draft_participant.user)
        create(:surrogate_draft_participant, draft_participant:, surrogate_participant: other)
        create(:surrogate_draft_participant, draft_participant: other, surrogate_participant: draft_participant)

        delete draft_participant_path(draft_participant)

        expect(draft.draft_participants).to contain_exactly(other)
        expect([ QueuedPick.count, Decklist.count, SurrogateDraftParticipant.count ]).to all(eq(0))
      end

      it 'does not let the owner remove themself' do
        own_participant = create(:draft_participant, draft:, user: draft.owner)

        get draft_path(draft)
        expect(response.parsed_body.at_css("form[action='#{draft_participant_path(own_participant)}']")).to be_nil

        expect { delete draft_participant_path(own_participant) }.not_to change(DraftParticipant, :count)
        expect(flash[:error]).to include("can't remove yourself")
      end

      it 'does not remove anyone once the draft has started' do
        draft.update!(status: DraftStatus.active)

        expect { delete draft_participant_path(draft_participant) }.not_to change(DraftParticipant, :count)
        expect(flash[:error]).to include('once the draft has started')
      end
    end

    context 'as another participant' do
      before { sign_in draft_participant.user }

      it 'does not show the remove button' do
        get draft_path(draft)
        expect(response.parsed_body.at_css("form[action='#{draft_participant_path(draft_participant)}']")).to be_nil
      end

      it 'does not remove anyone' do
        expect { delete draft_participant_path(draft_participant) }.not_to change(DraftParticipant, :count)
        expect(flash[:error]).to include('Only the draft owner')
      end
    end
  end

  describe 'GET #picks' do
    let(:draft) { create(:draft) }
    let(:user) { create(:user) }
    let(:draft_participant) { create(:draft_participant, draft: draft) }

    before do
      sign_in user
    end

    it 'returns a successful response' do
      get picks_draft_participant_path(draft_participant)
      expect(response).to be_successful
    end
  end

  describe 'GET #pick_queue' do
    let(:draft) { create(:draft) }
    let(:user) { create(:user) }
    let(:draft_participant) { create(:draft_participant, draft: draft, user: user) }

    before do
      sign_in user
    end

    it 'returns a successful response' do
      get pick_queue_draft_participant_path(draft_participant)
      expect(response).to be_successful
    end

    context "when draft participant is not current user" do
      let(:draft_participant) { create(:draft_participant, draft: draft) }
      it "redirects to draft" do
        get pick_queue_draft_participant_path(draft_participant)
        expect(response).to redirect_to draft_path(draft)
      end
    end
  end
end
