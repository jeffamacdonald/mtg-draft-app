require 'rails_helper'

RSpec.describe Clients::Scryfall do
  describe '#get_card' do
    let(:card_name) { "Austere Command" }
    let(:scryfall_response) do
      {
        "name": card_name,
        "layout": "normal",
        "image_uris": {
          "small": "httpblah",
          "normal": "httpblah"
        },
        "mana_cost": "{4}{W}{W}",
        "cmc": 6,
        "type_line": "Sorcery",
        "oracle_text": "Choose two —\n• Destroy all artifacts.\n• Destroy all enchantments.\n• Destroy all creatures with converted mana cost 3 or less.\n• Destroy all creatures with converted mana cost 4 or greater.",
        "color_identity": ["W"],
        "set": "LRW"
      }
    end
    let(:status_code) {200}
    let!(:scryfall_stub) do
      stub_request(:get, "#{described_class::BASE_URL}/cards/named?#{scryfall_params}")
        .to_return(status: status_code, body: scryfall_response.to_json, headers: { "Content-Type" => "application/json" })
    end
    let(:set) { nil }
    let(:import_card) do
      Import::Card.new(name: card_name, set: set)
    end

    context 'when params contains only name' do
      let(:scryfall_params) { "exact=#{card_name}" }
      let(:encoded_faraday_params) {"/cards/named?exact=Austere+Command"}

      subject { described_class.new.get_card(card_name) }

      it 'calls scryfall with only name' do
        subject
        expect(scryfall_stub).to have_been_requested
      end

      it 'name is encoded' do
        expect_any_instance_of(Faraday::Connection).to receive(:get)
          .with(encoded_faraday_params).and_call_original
        subject
      end

      it 'sanitizes response' do
        expect(CardSanitizer).to receive(:call).with(scryfall_response, import_card)
        subject
      end

      context 'when scryfall returns 404 status' do
        let(:status_code) {404}

        it 'returns nil' do
          expect{subject}.to raise_error Faraday::ResourceNotFound
        end
      end
    end

    context 'when params contain both name and set' do
      let(:set) {'leb'}
      let(:scryfall_params) { "exact=#{card_name}&set=#{set}" }

      subject { described_class.new.get_card(card_name, set) }

      it 'calls scryfall with name and set' do
        subject
        expect(scryfall_stub).to have_been_requested
      end
    end
  end

  describe '#get_card_list' do
    let(:bolt_card_hash) do
      {
        "name": "Lightning Bolt",
        "layout": "something",
        "image_uris": {
          "small": "httpblah",
          "normal": "httpblah"
        },
        "mana_cost": "{R}",
        "cmc": 1,
        "type_line": "Instant",
        "oracle_text": "Deal 3 damage to any target.",
        "color_identity": ["R"],
        "set": "LEB"
      }
    end
    let(:bob_card_hash) do
      {
        "name": "Dark Confidant",
        "layout": "normal",
        "image_uris": {
          "small": "httpblahsmall",
          "normal": "httpblahnormal"
        },
        "mana_cost": "{1}{B}",
        "cmc": 2,
        "type_line": "Creature - Human Wizard",
        "oracle_text": "At the beginning of your upkeep, reveal the top card of your library and put that card into your hand. You lose life equal to its converted mana cost.",
        "color_identity": ["B"],
        "power": 2,
        "toughness": 1,
        "set": "RAV"
      }
    end
    let(:scryfall_response) do
      {
        "not_found": [{
          "name": bad_query_data.name,
          "set": bad_query_data.set
        }],
        "data": [bolt_card_hash, bob_card_hash]
      }
    end
    let!(:scryfall_stub) do
      stub_request(:post, "#{described_class::BASE_URL}/cards/collection").with(body: params)
        .to_return(status: 200, body: scryfall_response.to_json, headers: { "Content-Type" => "application/json" })
    end
    let(:bolt) do
      Import::Card.new(
        count: 1,
        name: "Lightning Bolt",
        set: "LEB"
      )
    end
    let(:bob) do
      Import::Card.new(
        count: 1,
        name: "Dark Confidant",
        set: "RAV"
      )
    end
    let(:bad_query_data) do
      Import::Card.new(
        count: 1,
        name: "Some Garbage",
        set: "LEB"
      )
    end
    let(:import_cards) { [bolt, bob, bad_query_data] }
    let(:params) do
      {
        "identifiers": [{
          name: bolt.name,
          set: bolt.set
        }, {
          name: bob.name,
          set: bob.set
        }, {
          name: bad_query_data.name,
          set: bad_query_data.set
        }]
      }
    end
    let(:expected_response) do
      [
        [
          CardSanitizer.call(bolt_card_hash, bolt),
          CardSanitizer.call(bob_card_hash, bob)
        ],
        ["#{bad_query_data.name} was not found."]
      ]
    end

    subject { described_class.new.get_card_list(import_cards) }

    it 'calls scryfall stub with expected params' do
      subject
      expect(scryfall_stub).to have_been_requested
    end

    it 'returns expected response' do
      expect(subject).to match_array(expected_response)
    end
  end

  describe '#get_card_list matching results to lines' do
    def printing(name, set, number, **attrs)
      { name: name, set: set, collector_number: number, layout: "normal", image_uris: { normal: "#{set}-#{number}" } }.merge(attrs)
    end

    def line(name, set, number = nil, count: 1)
      Import::Card.new(count: count, name: name, set: set, collector_number: number)
    end

    def import(lines, data)
      stub_request(:post, "#{described_class::BASE_URL}/cards/collection")
        .to_return(status: 200, body: { data: data, not_found: [] }.to_json, headers: { "Content-Type" => "application/json" })
      described_class.new.get_card_list(lines)
    end

    it "asks for a line with a version number by set and number" do
      import([ line("Mana Crypt", "2XM", "361") ], [])

      expect(a_request(:post, "#{described_class::BASE_URL}/cards/collection")
        .with(body: { identifiers: [ { set: "2XM", collector_number: "361" } ] })).to have_been_made
    end

    it "gives each version of a card its own image and count" do
      cards, errors = import(
        [ line("Mana Crypt", "2XM", "361", count: 2), line("Mana Crypt", "2XM", "270") ],
        [ printing("Mana Crypt", "2xm", "270"), printing("Mana Crypt", "2xm", "361") ])

      expect(errors).to be_empty
      expect(cards.map { |c| [ c.image_uri, c.count ] }).to eq([ [ "2xm-361", 2 ], [ "2xm-270", 1 ] ])
    end

    it "does not confuse a name that contains another" do
      cards, _ = import(
        [ line("Balance", "AAA", count: 3), line("Restore Balance", "AAA") ],
        [ printing("Restore Balance", "aaa", "2"), printing("Balance", "aaa", "1") ])

      expect(cards.map { |c| [ c.name, c.count ] }).to eq([ [ "Balance", 3 ], [ "Restore Balance", 1 ] ])
    end

    it "reports a number that belongs to a different card" do
      cards, errors = import([ line("Mana Crypt", "2XM", "129") ], [ printing("Grim Lavamancer", "2xm", "129") ])

      expect(cards).to be_empty
      expect(errors).to eq([ "Mana Crypt [2XM:129] was not found." ])
    end

    it "ignores accents and case in names" do
      cards, errors = import([ line("lim-dul's vault", "ALL", "1") ], [ printing("Lim-Dûl's Vault", "all", "1") ])

      expect(errors).to be_empty
      expect(cards.size).to eq(1)
    end

    it "accepts the alternate name printed on a version and keeps the card's real name" do
      cards, errors = import(
        [ line("Hadoken", "SLD", "675") ],
        [ printing("Lightning Bolt", "sld", "675", flavor_name: "Hadoken") ])

      expect(errors).to be_empty
      expect(cards.first.name).to eq("Lightning Bolt")
      expect(cards.first.image_uri).to eq("sld-675")
    end

    it "imports the front side of a reversible card" do
      faces = [ "Scavenger Regent", "Exude Toxin" ].map do |face|
        { name: face, mana_cost: "{3}{B}", cmc: 4.0, type_line: "Creature — Dragon", oracle_text: "Flying", power: "4", toughness: "4", image_uris: { normal: face } }
      end
      data = { name: "Scavenger Regent // Exude Toxin // Scavenger Regent", set: "tdm", collector_number: "379",
        layout: "reversible_card", color_identity: [ "B" ], card_faces: faces }

      cards, errors = import([ line("Scavenger Regent", "TDM", "379") ], [ data ])

      expect(errors).to be_empty
      expect(cards.first.to_h).to include(name: "Scavenger Regent", cmc: 4.0, type_line: "Creature — Dragon",
        image_uri: "Scavenger Regent", color_identity: [ "B" ])
    end

    [ "Delver of Secrets // Insectile Aberration", "Delver of Secrets" ].each do |listed_name|
      it "imports the front face for a card listed as #{listed_name}" do
        faces = [ "Delver of Secrets", "Insectile Aberration" ].map do |face|
          { name: face, mana_cost: "{U}", type_line: "Creature", colors: [ "U" ], image_uris: { normal: face } }
        end
        data = printing("Delver of Secrets // Insectile Aberration", "isd", "51", layout: "transform", card_faces: faces)

        cards, errors = import([ line(listed_name, "ISD", "51") ], [ data ])

        expect(errors).to be_empty
        expect(cards.first.name).to eq("Delver of Secrets")
        expect(cards.first.image_uri).to eq("Delver of Secrets")
      end
    end
  end
end
