require "rails_helper"

RSpec.describe Broadcast::PickUpdateJob, type: :job do
  let!(:draft) { create :draft }
  let!(:dp1) { create :draft_participant, draft:, draft_position: 1 }
  let!(:dp2) { create :draft_participant, draft:, draft_position: 2 }
  let!(:dp3) { create :draft_participant, draft:, draft_position: 3 }
  let(:cube_card) { create :cube_card, cube: draft.cube }
  let!(:pick) { create :participant_pick, draft_participant: dp1, cube_card:, pick_number: 1 }
  let!(:next_pick) { create :participant_pick, draft_participant: dp2, cube_card: nil, pick_number: 2 }

  # [ streamables, options ] for every broadcast
  def broadcasts(participant_pick = pick)
    calls = []
    allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to) { |*streamables, **opts| calls << [ streamables, opts ] }
    described_class.perform_now(participant_pick)
    calls
  end

  def sent_to(calls, target)
    calls.select { |_, opts| opts[:target] == target }
  end

  def html(call)
    Nokogiri::HTML5.fragment("<table><thead>#{call.last[:content]}</thead></table>")
  end

  it "sends the changed pick cell and the timer to the draft's shared stream" do
    calls = broadcasts

    cell = sent_to(calls, "participant_pick_#{pick.id}")
    expect(cell.map(&:first)).to eq([ [ draft ] ])
    expect(cell.first.last[:content]).to include(cube_card.card.name)
    expect(sent_to(calls, "draft_#{draft.id}_timer").map(&:first)).to eq([ [ draft ] ])
  end

  it "sends the header, highlighting who is on the clock, to each drafter" do
    headers = sent_to(broadcasts, "draft_#{draft.id}_pick_list_header")

    expect(headers.map(&:first)).to match_array([ dp1, dp2, dp3 ].map { |p| [ draft, p.user ] })
    expect(html(headers.first).css("th.is-active").text.strip).to eq(dp2.display_name)
  end

  it "sends the picked card, marked as picked, to each drafter" do
    tiles = sent_to(broadcasts, "magic_card_#{cube_card.id}")

    expect(tiles.map(&:first)).to match_array([ dp1, dp2, dp3 ].map { |p| [ draft, p.user ] })
    content = tiles.first.last[:content]
    expect(content).to include(%(id="magic_card_#{cube_card.id}"), "cube_card__img__picked", "draft_id=#{draft.id}")
  end

  it "renders the card and header once per distinct display setting" do
    dp2.user.update_columns(default_display: "text")
    dp3.user.update_columns(pick_list_size: "small-text")
    calls = broadcasts

    expect(sent_to(calls, "magic_card_#{cube_card.id}").map { |_, o| o[:content] }.uniq.size).to eq(2)
    expect(sent_to(calls, "draft_#{draft.id}_pick_list_header").map { |_, o| o[:content] }.uniq.size).to eq(2)
  end

  it "sends no card for a skipped pick" do
    next_pick.update!(skipped: true)

    targets = broadcasts(next_pick).map { |_, opts| opts[:target] }

    expect(targets).to include("participant_pick_#{next_pick.id}")
    expect(targets.grep(/magic_card/)).to be_empty
  end

  it "does not query per drafter" do
    (4..8).each { |position| create :draft_participant, draft: draft, draft_position: position }
    broadcasts # warm-up
    queries = 0
    sub = ActiveSupport::Notifications.subscribe("sql.active_record") { |*, p| queries += 1 unless p[:name] == "SCHEMA" }
    broadcasts
    ActiveSupport::Notifications.unsubscribe(sub)
    expect(queries).to be <= 15
  end
end
