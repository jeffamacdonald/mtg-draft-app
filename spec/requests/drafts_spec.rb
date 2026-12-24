require 'rails_helper'

RSpec.describe DraftsController, type: :request do
  describe 'GET #index' do
    let(:user) { create(:user) }

    before do
      sign_in user
    end

    it 'returns a successful response' do
      get drafts_path
      expect(response).to be_successful
    end
  end

  describe 'GET #new' do
    let(:user) { create(:user) }

    before do
      sign_in user
    end

    it 'returns a successful response' do
      get new_draft_path
      expect(response).to be_successful
    end
  end

  describe 'GET #show' do
    let(:draft) { create(:draft) }
    let(:user) { create(:user) }

    before do
      sign_in user
    end

    it 'returns a successful response' do
      get draft_path(draft)
      expect(response).to be_successful
    end
  end

  describe 'managing a draft you do not own' do
    let(:draft) { create(:draft, status: DraftStatus.pending) }

    before do
      sign_in create(:user)
    end

    def expect_rejection
      expect(response).to redirect_to(draft_path(draft))
      expect(flash[:error]).to include('Only the draft owner')
      expect(draft.reload.status).to eq(DraftStatus.pending)
    end

    it 'does not show the edit page' do
      get edit_draft_path(draft)
      expect_rejection
    end

    it 'does not update the draft' do
      patch draft_path(draft), params: { draft: { status: DraftStatus.active } }
      expect_rejection
    end

    it 'does not start the draft' do
      post start_draft_path(draft)
      expect_rejection
    end

    it 'does not open the draft for joining' do
      post open_joining_draft_path(draft)
      expect_rejection
    end
  end

  describe 'moving a draft from pending to active' do
    let(:draft) { create(:draft, status: DraftStatus.pending) }

    context 'as the owner' do
      before { sign_in draft.owner }

      it 'opens a pending draft for joining' do
        post open_joining_draft_path(draft)
        expect(draft.reload).to be_joinable
      end

      it 'does not reopen a draft that has started' do
        draft.update!(status: DraftStatus.active)
        post open_joining_draft_path(draft)
        expect(draft.reload).to be_active
      end

      it 'does not start a draft that has not been opened for joining' do
        post start_draft_path(draft)
        expect(draft.reload).to be_pending
        expect(flash[:error]).to include('open for joining')
      end

      it 'starts a joinable draft' do
        create(:draft_participant, draft:)
        draft.update!(status: DraftStatus.joinable)
        post start_draft_path(draft)
        expect(draft.reload).to be_active
        expect(draft.participant_picks.count).to eq(draft.rounds)
      end

      it 'offers only the next step on the draft page' do
        get draft_path(draft)
        expect(response.body).to include('Open for Joining')
        expect(response.body).not_to include('Start Draft')

        draft.update!(status: DraftStatus.joinable)
        get draft_path(draft)
        expect(response.body).to include('Start Draft')
        expect(response.body).not_to include('Open for Joining')
      end
    end

    it 'shows other users the join button only once the draft is joinable' do
      sign_in create(:user)
      join_link = "a[href='#{new_draft_participant_path(draft_id: draft.id)}']"

      get draft_path(draft)
      expect(response.parsed_body.at_css(join_link)).to be_nil
      expect(response.body).not_to include('Open for Joining')

      draft.update!(status: DraftStatus.joinable)
      get draft_path(draft)
      expect(response.parsed_body.at_css(join_link)).to be_present
    end
  end

  describe 'POST #add_participant' do
    let(:owner) { create(:user) }
    let(:other) { create(:user) }
    let(:draft) { create(:draft, status: DraftStatus.pending, owner:) }

    context 'as the owner' do
      before { sign_in owner }

      it 'adds the user to a pending draft' do
        expect { post add_participant_draft_path(draft), params: { user_id: other.id } }
          .to change { draft.draft_participants.where(user: other).count }.by(1)
      end

      it 'adds the user to a joinable draft' do
        draft.update!(status: DraftStatus.joinable)
        expect { post add_participant_draft_path(draft), params: { user_id: other.id } }
          .to change { draft.draft_participants.where(user: other).count }.by(1)
      end

      it 'does not add the same user twice' do
        post add_participant_draft_path(draft), params: { user_id: other.id }
        expect { post add_participant_draft_path(draft), params: { user_id: other.id } }
          .not_to change(DraftParticipant, :count)
      end

      it 'does not add users once the draft has started' do
        draft.update!(status: DraftStatus.active)
        expect { post add_participant_draft_path(draft), params: { user_id: other.id } }
          .not_to change(DraftParticipant, :count)
      end
    end

    context 'as someone else' do
      before { sign_in other }

      it 'does not add anyone' do
        expect { post add_participant_draft_path(draft), params: { user_id: other.id } }
          .not_to change(DraftParticipant, :count)
      end
    end
  end

  describe 'GET #edit' do
    let(:user) { create(:user) }

    before do
      sign_in user
    end

    context 'when the draft status is pending' do
      let(:draft) { create(:draft, status: DraftStatus.pending, owner: user) }

      it 'returns a successful response' do
        get edit_draft_path(draft)
        expect(response).to be_successful
      end
    end

    context 'when the draft status is not pending' do
      let(:draft) { create(:draft, status: DraftStatus.active, owner: user) }

      it 'redirects to the draft show page' do
        get edit_draft_path(draft)
        expect(response).to redirect_to(draft_path(draft))
      end
    end
  end

  describe 'PATCH #update' do
    let(:draft) { create(:draft, owner: user) }
    let(:valid_params) { { status: DraftStatus.active } }
    let(:user) { create(:user) }

    before do
      sign_in user
    end

    it 'updates the draft' do
      patch draft_path(draft), params: { draft: valid_params }
      expect(draft.reload.status).to eq(DraftStatus.active)
    end

    it 'redirects to the draft show page' do
      patch draft_path(draft), params: { draft: valid_params }
      expect(response).to redirect_to(draft_path(draft))
    end
  end

  describe 'POST #create' do
    let(:user) { create(:user) }
    let(:cube) { create(:cube) }

    context "with a deleted cube" do
      let(:cube) { create(:cube, soft_delete: true) }

      before { sign_in user }

      it "does not create a draft" do
        expect {
          post drafts_path, params: { draft: { name: "Test Draft", rounds: 3, cube_id: cube.id, transfers_allowed: "0" } }
        }.to raise_error(ActiveRecord::RecordNotFound).and not_change { Draft.count }
      end
    end

    context 'with valid parameters' do
      let(:valid_params) do
        {
          draft: {
            name: 'Test Draft',
            rounds: 3,
            cube_id: cube.id,
            transfers_allowed: "0" # the form always sends it
          }
        }
      end

      before do
        sign_in user
      end

      it 'creates a new draft with one participant' do
        expect {
          post drafts_path, params: valid_params
        }.to change { Draft.count }.by(1)
          .and change { DraftParticipant.count }.by(1)
        expect(DraftParticipant.last.display_name).to eq user.username
      end

      it 'redirects to the drafts index page' do
        post drafts_path, params: valid_params
        expect(response).to redirect_to(drafts_path)
      end
    end

    context 'when not authenticated' do
      let(:invalid_params) do
        {
          draft: {
            name: 'Test Draft',
            rounds: 3,
            cube_id: cube.id
          }
        }
      end

      it 'does not create a new draft' do
        expect {
          post drafts_path, params: invalid_params
        }.to_not change { Draft.count }
      end

      it 'redirects to the sign-in page' do
        post drafts_path, params: invalid_params
        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end
end
