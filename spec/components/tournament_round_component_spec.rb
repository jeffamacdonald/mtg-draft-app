require "rails_helper"

RSpec.describe TournamentRoundComponent, type: :component do
  include ViewComponent::TestHelpers

  let(:draft) { create(:draft, status: DraftStatus.completed) }
  let(:kind) { "swiss" }
  let(:tournament) do
    create_list(:draft_participant, 4, draft:)
    kind == "swiss" ? Tournaments::Create.call(draft:, kind:, swiss_rounds: 2) : Tournaments::Create.call(draft:, kind:)
  end
  let(:round) { tournament.tournament_rounds.first }

  def option_labels(rendered)
    rendered.css("select option").map(&:text).uniq
  end

  it "titles Swiss rounds by number" do
    rendered = render_inline(described_class.new(round:))

    expect(rendered.css(".card-header").text).to eq("Swiss Round 1")
  end

  it "offers one result form with a select per match when editable, with draw options in Swiss" do
    rendered = render_inline(described_class.new(round:, editable: true))

    expect(rendered.css("form").size).to eq(1)
    expect(rendered.css("select").size).to eq(2)
    expect(rendered.css("input[type=submit]").size).to eq(1)
    expect(option_labels(rendered).grep(/Draw/)).not_to be_empty
  end

  it "shows scores without forms when not editable" do
    Tournaments::ReportMatch.call(match: round.tournament_matches.first, player1_wins: 2, player2_wins: 1)
    rendered = render_inline(described_class.new(round:))

    expect(rendered.css("form")).to be_empty
    expect(rendered.text).to include("2-1")
  end

  it "preselects a reported result when editable" do
    Tournaments::ReportMatch.call(match: round.tournament_matches.first, player1_wins: 2, player2_wins: 1)
    rendered = render_inline(described_class.new(round:, editable: true))

    expect(rendered.css("option[selected]").map { |option| option["value"] }).to eq([ "2-1-0" ])
  end

  context "when single elimination" do
    let(:kind) { "single_elimination" }

    it "titles by bracket stage, shows seeds, and offers no draws" do
      rendered = render_inline(described_class.new(round:, editable: true))

      expect(rendered.css(".card-header").text).to eq("Semifinals")
      expect(rendered.text).to match(/\(1\)/)
      expect(option_labels(rendered).grep(/Draw/)).to be_empty
    end
  end
end
