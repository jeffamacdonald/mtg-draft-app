require 'rails_helper'

# Regression coverage for the cube card list on an active draft's show page.
RSpec.describe "GET /drafts/:id (active draft cube list)", type: :request do
  let(:cube) { create(:cube) }
  let(:draft) { create(:draft, cube: cube, status: DraftStatus.active) }
  let(:user) { create(:user) }

  before { sign_in user }

  def add_card(name:, color: [ "W" ], cmc: 2, type_line: "Creature - Elf", card_text: "Some text", **attrs)
    card = create(:card, name: name, color_identity: color, cmc: cmc, type_line: type_line, card_text: card_text)
    create(:cube_card, cube: cube, card: card, color_identity: color, custom_cmc: cmc, **attrs)
  end

  def card_ids_in_page
    response.body.scan(/id="magic_card_([0-9a-f-]{36})"/).flatten
  end

  def section_titles
    response.body.scan(/<div class="card-header fw-bold">([^<]+)<\/div>/).flatten
  end

  it "renders active cube cards and omits soft-deleted ones" do
    shown = add_card(name: "Shown Card")
    hidden = add_card(name: "Hidden Card", soft_delete: true)

    get draft_path(draft)

    expect(response).to be_successful
    expect(card_ids_in_page).to include(shown.id)
    expect(card_ids_in_page).not_to include(hidden.id)
  end

  it "subscribes to the streams and renders the targets that pick broadcasts use" do
    participant = create(:draft_participant, draft: draft, user: user)

    get draft_path(draft)

    [ draft, [ draft, user ] ].each do |streamables|
      expect(response.body).to include(Turbo::StreamsChannel.signed_stream_name(streamables))
    end
    expect(response.body).to include(%(id="draft_#{draft.id}_timer"), %(id="draft_#{draft.id}_pick_list_header"))
    expect(response.body).to include(picks_draft_participant_path(participant))
  end

  it "filters the cube list by the search query" do
    elf = add_card(name: "Elf", cmc: 2)
    giant = add_card(name: "Giant", cmc: 5)

    get draft_path(draft, filters: { query: "mv>=4" })

    expect(card_ids_in_page).to eq([ giant.id ])
    expect(response.body).to include('value="mv&gt;=4"')
    expect(card_ids_in_page).not_to include(elf.id)
  end

  # Browsers restore the last typed value on reload, which would hide an Advanced search
  it "stops the browser from restoring an old value into the search box" do
    get draft_path(draft, filters: { query: "mv>=4" })

    expect(response.body[/<input[^>]*data-filterable-target="search"[^>]*>/]).to include('autocomplete="off"', 'value="mv&gt;=4"')
  end

  it "groups cards into color sections in display order" do
    add_card(name: "W Card", color: [ "W" ])
    add_card(name: "U Card", color: [ "U" ])
    add_card(name: "B Card", color: [ "B" ])
    add_card(name: "R Card", color: [ "R" ])
    add_card(name: "G Card", color: [ "G" ])
    add_card(name: "Gold Card", color: [ "U", "R" ])
    add_card(name: "Colorless Card", color: [ "C" ])
    add_card(name: "Land Card", color: [ "L" ], type_line: "Land", card_text: "{T}: Add {C}.")

    get draft_path(draft)

    expect(section_titles).to eq(%w[White Blue Black Red Green Gold Colorless Land])
  end

  it "sorts cards by cmc, then creatures first, then name" do
    late = add_card(name: "A Late Spell", cmc: 5, type_line: "Sorcery")
    spell = add_card(name: "A Spell", cmc: 1, type_line: "Instant")
    creature_b = add_card(name: "B Creature", cmc: 1, type_line: "Creature - Elf")
    creature_a = add_card(name: "A Creature", cmc: 1, type_line: "Creature - Elf")

    get draft_path(draft)

    expect(card_ids_in_page).to eq([ creature_a, creature_b, spell, late ].map(&:id))
  end

  it "shows card names in text-only mode" do
    user.update!(default_display: "text")
    add_card(name: "Textual Card")

    get draft_path(draft)

    expect(response.body).to include("Textual Card")
    expect(response.body).not_to include("cube_card__img")
  end

  it "applies a view switch on the same request" do
    add_card(name: "Switched Card")

    get draft_path(draft), params: { filters: { text_only: 1, image_size: "lg" } }

    expect(response.body).not_to include("cube_card__img")
    expect(response.body).to include("Large Image View")
  end

  it "shows card images in image mode" do
    card = add_card(name: "Pictured Card")

    get draft_path(draft)

    expect(response.body).to include(card.custom_image)
    expect(response.body).to include("cube_card__img")
  end

  describe "filters" do
    let!(:cheap_white) { add_card(name: "Cheap White", color: [ "W" ], cmc: 1, type_line: "Creature - Elf", card_text: "Flying") }
    let!(:pricey_blue) { add_card(name: "Pricey Blue", color: [ "U" ], cmc: 5, type_line: "Sorcery", card_text: "Draw cards") }

    it "filters by mana value" do
      get draft_path(draft), params: { filters: { query: "mv=5" } }
      expect(card_ids_in_page).to eq([ pricey_blue.id ])
    end

    it "filters by color" do
      get draft_path(draft), params: { filters: { query: "c:w" } }
      expect(card_ids_in_page).to eq([ cheap_white.id ])
    end

    it "filters by oracle text" do
      get draft_path(draft), params: { filters: { query: "o:flying" } }
      expect(card_ids_in_page).to eq([ cheap_white.id ])
    end

    it "filters by card type" do
      get draft_path(draft), params: { filters: { query: "t:sorcery" } }
      expect(card_ids_in_page).to eq([ pricey_blue.id ])
    end
  end

  describe "cube list frame requests" do
    let!(:card) { add_card(name: "Framed Card") }

    it "renders only the cube list, filtered, without the rest of the page" do
      other = add_card(name: "Other Card")

      get draft_path(draft, filters: { query: "Framed" }), headers: { "Turbo-Frame" => "cube_list" }

      expect(response).to be_successful
      expect(response.body).to include('<turbo-frame id="cube_list"')
      expect(card_ids_in_page).to eq([ card.id ])
      expect(card_ids_in_page).not_to include(other.id)
      expect(response.body).not_to include("draft_#{draft.id}_pick_list", "draft_#{draft.id}_timer", "<head")
    end

    it "marks picked cards without loading the pick records" do
      participant = create(:draft_participant, draft: draft, user: user)
      create(:participant_pick, draft_participant: participant, cube_card: card)
      loaded = []
      subscriber = ->(*, payload) { loaded << payload[:class_name] }

      ActiveSupport::Notifications.subscribed(subscriber, "instantiation.active_record") do
        get draft_path(draft), headers: { "Turbo-Frame" => "cube_list" }
      end

      expect(response.body).to match(/id="magic_card_#{card.id}"[^>]*>\s*<div class="d-flex">\s*<img[^>]*cube_card__img__picked/)
      expect(loaded).to include("Draft")
      expect(loaded).not_to include("ParticipantPick")
    end

    it "renders the whole page for a normal visit" do
      get draft_path(draft)

      expect(response.body).to include('<turbo-frame id="cube_list"', "draft_#{draft.id}_pick_list", "draft_#{draft.id}_timer")
      expect(card_ids_in_page).to eq([ card.id ])
    end
  end

  describe "picked cards" do
    let(:participant) { create(:draft_participant, draft: draft) }
    let!(:picked) { add_card(name: "Picked Card") }
    let!(:available) { add_card(name: "Available Card") }

    before { create(:participant_pick, draft_participant: participant, cube_card: picked) }

    it "strikes through picked cards in text-only mode" do
      user.update!(default_display: "text")

      get draft_path(draft)

      expect(response.body).to match(/text-decoration-line-through">\s*Picked Card/)
      expect(response.body).not_to match(/text-decoration-line-through">\s*Available Card/)
    end

    it "marks picked cards in image mode" do
      get draft_path(draft)

      expect(response.body).to match(/id="magic_card_#{picked.id}"[^>]*>\s*<div class="d-flex">\s*<img[^>]*cube_card__img__picked/)
      expect(response.body).to match(/id="magic_card_#{available.id}"[^>]*>\s*<div class="d-flex">\s*<img[^>]*class="flex-fill cube_card__img"/)
    end
  end

  describe "empty pick cells" do
    let(:participant) { create(:draft_participant, draft: draft) }
    let!(:empty_pick) { create(:participant_pick, draft_participant: participant, cube_card: nil, comment: "see https://example.com/x") }

    it "links to a lazily loaded edit form instead of embedding one" do
      get draft_path(draft)

      expect(response.body).to include(edit_participant_pick_path(empty_pick))
      expect(response.body).to include("participant_pick_#{empty_pick.id}_comment")
      expect(response.body).not_to include('name="participant_pick[comment]"')
    end

    it "links an empty cell with no comment to its edit form" do
      blank = create(:participant_pick, draft_participant: participant, cube_card: nil, comment: "")

      get draft_path(draft)

      cell = response.body[%r{<td\s+id="participant_pick_#{blank.id}".*?</td>}m]
      expect(cell).to include(%(href="#{edit_participant_pick_path(blank)}"))
      expect(cell).to include("participant_pick_#{blank.id}_comment")
      expect(cell).not_to include("<a target")
    end

    it "keeps links inside comments clickable" do
      get draft_path(draft)

      link = response.body[%r{<a [^>]*href="https://example.com/x"[^>]*>}] || response.body[%r{<a [^>]*example.com/x[^>]*>}]
      expect(link).to include('target="_blank"')
      expect(link).to include("z-index")
    end
  end

  describe "cube tiles" do
    let!(:card) { add_card(name: "Tile Card") }

    def tile_for(cube_card)
      response.body[%r{<a [^>]*id="magic_card_#{cube_card.id}".*?</a>}m]
    end

    it "links each tile to the card route in the modal frame" do
      get draft_path(draft)

      tile = tile_for(card)
      expect(tile).to include('data-turbo-frame="modal"')
      href = CGI.unescapeHTML(tile[/href="([^"]*)"/, 1])
      expect(href).to eq(route_display_card_path(cube_card_id: card.id, draft_id: draft.id))
    end

    it "uses the large column class for large images" do
      user.update!(default_image_size: "lg")

      get draft_path(draft)

      expect(tile_for(card)).to include('class="col-md col-6"')
    end

    it "uses the small column class for other image sizes" do
      user.update!(default_image_size: "sm")

      get draft_path(draft)

      expect(tile_for(card)).to include('class="col-md col-3"')
    end

    it "renders the card image with the stored image URL" do
      get draft_path(draft)

      expect(tile_for(card)).to include(%(src="#{card.custom_image}"))
      expect(tile_for(card)).to include('class="flex-fill cube_card__img"')
    end
  end

  describe "pick grid cells" do
    let(:participant) { create(:draft_participant, draft: draft) }

    def cell_for(pick)
      response.body[%r{<td id="participant_pick_#{pick.id}".*?</td>}m]
    end

    it "shows the picked card's name colored by its identity" do
      white_pick = create(:participant_pick, draft_participant: participant, cube_card: add_card(name: "Plains Walker", color: [ "W" ]), pick_number: 1)
      black_pick = create(:participant_pick, draft_participant: participant, cube_card: add_card(name: "Night Wraith", color: [ "B" ]), pick_number: 2)
      gold_pick = create(:participant_pick, draft_participant: participant, cube_card: add_card(name: "Izzet Mage", color: [ "U", "R" ]), pick_number: 3)

      get draft_path(draft)

      expect(cell_for(white_pick)).to include("Plains Walker").and include("bg-white")
      expect(cell_for(black_pick)).to include("Night Wraith").and include("bg-black").and include("text-white")
      expect(cell_for(gold_pick)).to include("Izzet Mage").and include("bg-gold")
    end

    it "labels skipped picks" do
      skipped = create(:participant_pick, draft_participant: participant, cube_card: nil, skipped: true, pick_number: 1)

      get draft_path(draft)

      expect(cell_for(skipped)).to include("SKIPPED")
    end

    it "does not issue more queries as more picks are made" do
      count_queries = lambda do
        queries = 0
        counter = ->(*, payload) { queries += 1 unless payload[:name] == "SCHEMA" || payload[:cached] }
        ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { get draft_path(draft) }
        queries
      end

      2.times { |i| create(:participant_pick, draft_participant: participant, cube_card: add_card(name: "Few #{i}")) }
      get draft_path(draft) # warm-up
      few = count_queries.call

      8.times { |i| create(:participant_pick, draft_participant: participant, cube_card: add_card(name: "Many #{i}")) }
      many = count_queries.call

      expect(many).to eq(few)
    end
  end

  it "does not issue more queries as the cube grows" do
    count_queries = lambda do
      queries = 0
      counter = ->(*, payload) { queries += 1 unless payload[:name] == "SCHEMA" || payload[:cached] }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { get draft_path(draft) }
      queries
    end

    2.times { |i| add_card(name: "Small #{i}") }
    get draft_path(draft) # warm-up: first request pays one-time query costs
    small = count_queries.call

    12.times { |i| add_card(name: "Large #{i}", color: %w[U B R G].sample(1)) }
    large = count_queries.call

    expect(large).to eq(small)
  end
end
