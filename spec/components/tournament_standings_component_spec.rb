require "rails_helper"

RSpec.describe TournamentStandingsComponent, type: :component do
  include ViewComponent::TestHelpers

  let(:draft) { create(:draft, status: DraftStatus.completed) }
  let(:tournament) do
    create_list(:draft_participant, 4, draft:)
    Tournaments::Create.call(draft:, kind: "swiss", swiss_rounds: 2)
  end
  let(:rows) do
    tournament.tournament_rounds.first.tournament_matches.each do |match|
      Tournaments::ReportMatch.call(match:, player1_wins: 2, player2_wins: 0)
    end
    Tournaments::Standings.call(tournament:)
  end

  it "lists a ranked row per player with points and percentages" do
    rendered = render_inline(described_class.new(rows:))

    expect(rendered.css("tbody tr").size).to eq(4)
    expect(rendered.css("tbody tr:first-child td").map { |cell| cell.text.strip }.first(3)).to eq([ "1", rows.first.player.draft_participant.display_name, "3" ])
    expect(rendered.text).to include("%")
  end

  it "offers a drop button for each remaining player only when droppable" do
    rows.first.player.update!(dropped: true)

    expect(render_inline(described_class.new(rows:)).css("a", text: "Drop")).to be_empty
    expect(render_inline(described_class.new(rows:, droppable: true)).css("a", text: "Drop").size).to eq(3)
  end
end
