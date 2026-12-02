require "rails_helper"

RSpec.describe TournamentListComponent, type: :component do
  include ViewComponent::TestHelpers

  let(:user) { create(:user) }

  def tournament_for(participant: nil, status: "active")
    draft = create(:draft, status: DraftStatus.completed)
    create(:draft_participant, draft:, user: participant) if participant
    create_list(:draft_participant, 3, draft:)
    create(:tournament, draft:, status:, swiss_rounds: 1)
  end

  it "splits the user's tournaments into active and completed, leaving out other drafts'" do
    active = tournament_for(participant: user)
    completed = tournament_for(participant: user, status: "completed")
    tournament_for

    component = described_class.new(user:)

    expect(component.instance_variable_get(:@active_tournaments)).to contain_exactly(active)
    expect(component.instance_variable_get(:@completed_tournaments)).to contain_exactly(completed)
  end

  it "orders each section newest first" do
    older = tournament_for(participant: user)
    newer = tournament_for(participant: user)
    older.update!(created_at: 1.day.ago)

    component = described_class.new(user:)

    expect(component.instance_variable_get(:@active_tournaments).to_a).to eq([ newer, older ])
  end

  it "shows Active and Completed tabs with a link to each tournament, Active selected" do
    active = tournament_for(participant: user)

    html = render_inline(described_class.new(user:))

    expect(html.css("[role=tab]").map { |tab| tab.text.strip }).to eq(%w[Active Completed])
    expect(html.css("[role=tab].active").map { |tab| tab.text.strip }).to eq([ "Active" ])
    expect(html.css(".tab-pane.active a").map { |link| link["href"] }).to eq([ "/tournaments/#{active.id}" ])
    expect(html.css(".tab-pane:not(.active)").text).to include("No tournaments here.")
  end
end
