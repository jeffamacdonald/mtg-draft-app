require 'rails_helper'

RSpec.describe "Draft availability", type: :request do
  let(:draft) { create :draft }
  let(:user) { create :user }
  let!(:draft_date) { draft.draft_dates.create!(date: Date.new(2027, 1, 5)) }

  describe "owner managing dates" do
    before { sign_in draft.owner }

    it "adds a range of dates on the chosen weekdays, skipping existing ones" do
      # Tue Jan 5 (existing), Fri Jan 8, Sat Jan 9, Fri Jan 15, Sat Jan 16
      post draft_draft_dates_path(draft), params: { start_date: "2027-01-05", end_date: "2027-01-16", weekdays: %w[2 5 6] }
      expect(draft.draft_dates.pluck(:date)).to match_array(%w[2027-01-05 2027-01-08 2027-01-09 2027-01-12 2027-01-15 2027-01-16].map { Date.parse(_1) })
    end

    it "adds a single date when no end date is given" do
      post draft_draft_dates_path(draft), params: { start_date: "2027-01-06", weekdays: (0..6).to_a }
      expect(draft.draft_dates.count).to eq(2)
    end

    it "rejects an end date before the start date" do
      post draft_draft_dates_path(draft), params: { start_date: "2027-01-10", end_date: "2027-01-06", weekdays: (0..6).to_a }
      expect(draft.draft_dates.count).to eq(1)
    end

    it "removes a date" do
      delete draft_draft_date_path(draft, draft_date)
      expect(draft.draft_dates.count).to eq(0)
    end
  end

  describe "non-owner" do
    before { sign_in user }

    it "cannot add dates" do
      post draft_draft_dates_path(draft), params: { start_date: "2027-01-06", weekdays: (0..6).to_a }
      expect(draft.draft_dates.count).to eq(1)
    end

    it "saves and updates their answers without joining the draft" do
      patch draft_availability_path(draft), params: { responses: { draft_date.id => "yes" } }
      patch draft_availability_path(draft), params: { responses: { draft_date.id => "maybe", "bogus" => "yes" } }

      expect(draft_date.responses.where(user:).pluck(:response)).to eq(["maybe"])
    end

    it "still saves answers once the draft is open for joining" do
      draft.update!(status: DraftStatus.joinable)
      patch draft_availability_path(draft), params: { responses: { draft_date.id => "yes" } }
      expect(draft_date.responses.where(user:).pluck(:response)).to eq([ "yes" ])
    end

    it "ignores invalid answers" do
      patch draft_availability_path(draft), params: { responses: { draft_date.id => "perhaps" } }
      expect(draft_date.responses.count).to eq(0)
    end

    it "renders the form and the results on the pending draft page" do
      draft_date.responses.create!(user:, response: "yes")
      get draft_availability_path(draft)
      expect(response).to have_http_status(:ok)
      get draft_path(draft)
      expect(response.body).to include("Calendar Availability", "If need be")
    end
  end
end
