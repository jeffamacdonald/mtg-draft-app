require "rails_helper"

RSpec.describe DraftListComponent, type: :component do
  include ViewComponent::TestHelpers

  let(:user) { create(:user) }
  let(:cube) { create(:cube) }

  def draft_with(status:, participant: nil)
    create(:draft, cube:, status:).tap do |draft|
      create(:draft_participant, draft:, user: participant) if participant
    end
  end

  it "splits drafts into the user's own, joinable pending, and spectatable active and completed" do
    own_pending = draft_with(status: DraftStatus.pending, participant: user)
    own_active = draft_with(status: DraftStatus.active, participant: user)
    joinable = draft_with(status: DraftStatus.pending)
    spectatable = draft_with(status: DraftStatus.active)
    own_completed = draft_with(status: DraftStatus.completed, participant: user)
    spectatable_completed = draft_with(status: DraftStatus.completed)

    component = described_class.new(user:)

    expect(component.instance_variable_get(:@active_drafts)).to contain_exactly(own_pending, own_active)
    expect(component.instance_variable_get(:@completed_drafts)).to contain_exactly(own_completed)
    expect(component.instance_variable_get(:@pending_drafts)).to contain_exactly(joinable)
    expect(component.instance_variable_get(:@spectator_drafts)).to contain_exactly(spectatable, spectatable_completed)
  end

  it "marks completed drafts in the spectate tab" do
    draft = draft_with(status: DraftStatus.completed)

    html = render_inline(described_class.new(user:))

    expect(html.css("#drafts-spectate").text).to include("#{draft.name} (completed)")
  end

  it "lists pending and joinable drafts in the join tab, marking the ones that aren't open yet" do
    pending_draft = draft_with(status: DraftStatus.pending)
    joinable = draft_with(status: DraftStatus.joinable)

    links = render_inline(described_class.new(user:)).css("#drafts-join a").map { |link| link.text.strip }

    expect(links).to contain_exactly("#{pending_draft.name} (not open yet)", joinable.name)
  end

  it "orders each section newest first" do
    older = draft_with(status: DraftStatus.active, participant: user)
    newer = draft_with(status: DraftStatus.active, participant: user)
    older.update!(created_at: 1.day.ago)

    component = described_class.new(user:)

    expect(component.instance_variable_get(:@active_drafts).to_a).to eq([ newer, older ])
  end

  it "shows a tab per section, with the user's active drafts first and selected" do
    own_active = draft_with(status: DraftStatus.active, participant: user)

    html = render_inline(described_class.new(user:))

    expect(html.css("[role=tab]").map { |tab| tab.text.strip }).to eq(%w[Active Completed Join Spectate])
    expect(html.css("[role=tab].active").map { |tab| tab.text.strip }).to eq([ "Active" ])
    expect(html.css(".tab-pane.active").text).to include(own_active.name)
    expect(html.css(".tab-pane:not(.active)").map { |pane| pane.text.strip }).to all(eq("No drafts here."))
  end
end
