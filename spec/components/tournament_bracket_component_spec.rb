require "rails_helper"

RSpec.describe TournamentBracketComponent, type: :component do
  include ViewComponent::TestHelpers

  let(:tournament) { create(:tournament, kind: "hybrid", cut_size: 4) }
  let(:players) { (1..4).map { |seed| create(:tournament_player, tournament:, seed:) } }
  let(:round) { create(:tournament_round, tournament:, number: 3, stage: "elimination") }

  def match(player1, player2, position, **results)
    create(:tournament_match, tournament_round: round, player1:, player2:, position:, **results)
  end

  def render_bracket(**options)
    rounds = tournament.tournament_rounds.includes(tournament_matches: [ { player1: :draft_participant }, { player2: :draft_participant } ])
    render_inline(described_class.new(rounds:, **options))
  end

  it "renders nothing before the elimination stage starts" do
    create(:tournament_round, tournament:, number: 1)

    expect(render_bracket.to_html).to be_blank
  end

  it "shows a column per round up to the final, with TBD slots for rounds not yet paired" do
    match(players[0], players[3], 0, player1_wins: 2, player2_wins: 0, reported_at: Time.current)
    match(players[1], players[2], 1)

    rendered = render_bracket

    expect(rendered.css(".bracket-round-title").map(&:text)).to eq([ "Semifinals", "Final" ])
    expect(rendered.css(".bracket-tbd").size).to eq(2)
    expect(rendered.css(".bracket-pair").size).to eq(1)
    expect(rendered.css(".bracket").first["style"]).to include("--bracket-columns: 2")
  end

  it "shows seeds and scores, and bolds the winner of a reported match" do
    match(players[0], players[3], 0, player1_wins: 2, player2_wins: 1, reported_at: Time.current)
    match(players[1], players[2], 1)

    rendered = render_bracket

    expect(rendered.css(".fw-bold span").map(&:text)).to eq([ "(1) #{players[0].display_name}", "2" ])
    expect(rendered.text).to include("(4) #{players[3].display_name}")
  end

  it "shows a first-round bye" do
    match(players[0], nil, 0, player1_wins: 2, reported_at: Time.current)
    match(players[1], players[2], 1)

    expect(render_bracket.css(".bracket-player").map { |node| node.text.squish }).to include("Bye")
  end

  it "uses the given title" do
    match(players[0], players[1], 0)

    expect(render_bracket(title: "Championship Bracket").css(".card-header").text).to eq("Championship Bracket")
  end
end
