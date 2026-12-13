require "rails_helper"

RSpec.describe Decklists::Metrics do
  def cube_card(name:, cmc:, type_line:, cost: "", colors: [ "C" ])
    card = create(:card, name:, cmc:, type_line:, cost:, color_identity: colors)
    create(:cube_card, card:, color_identity: colors)
  end

  let(:bear) { cube_card(name: "Bear", cmc: 2, type_line: "Creature — Bear", cost: "{1}{G}", colors: [ "G" ]) }
  let(:bolt) { cube_card(name: "Bolt", cmc: 1, type_line: "Instant", cost: "{R}", colors: [ "R" ]) }
  let(:charm) { cube_card(name: "Charm", cmc: 9, type_line: "Artifact Creature — Golem", cost: "{7}{W/U}{R}", colors: %w[W U R]) }
  let(:land) { cube_card(name: "Wasteland", cmc: 0, type_line: "Land", colors: [ "L" ]) }
  let(:forest) { DecklistEntry.new(card: create(:card, name: "Forest", cmc: 0, type_line: "Basic Land — Forest", cost: nil, color_identity: [ "L" ]), source: "added", zone: "main") }

  subject(:result) { described_class.call(items: [ bear, bolt, charm, land, forest ]) }

  it "counts cards and lands, and averages cmc without lands" do
    expect(result).to have_attributes(total: 5, lands: 2, average_cmc: 4.0)
  end

  it "builds a curve of creatures and other spells, with 7+ combined" do
    expect(result.curve[1]).to eq({ creature: 0, other: 1 })
    expect(result.curve[2]).to eq({ creature: 1, other: 0 })
    expect(result.curve[7]).to eq({ creature: 1, other: 0 })
    expect(result.curve[0]).to eq({ creature: 0, other: 0 })
  end

  it "counts cards per color, with multicolor cards in each of their colors" do
    expect(result.colors).to include("G" => 1, "R" => 2, "W" => 1, "U" => 1, "B" => 0, "Multicolor" => 1, "Land" => 2)
  end

  it "counts colored mana symbols, with a hybrid symbol counting for both colors" do
    expect(result.pips).to eq("W" => 1, "U" => 1, "B" => 0, "R" => 2, "G" => 1)
  end

  it "counts card types, with a card counting once per type" do
    expect(result.types).to include("Creature" => 2, "Artifact" => 1, "Instant" => 1, "Land" => 2, "Sorcery" => 0)
  end

  it "handles an empty list" do
    expect(described_class.call(items: [])).to have_attributes(total: 0, average_cmc: nil)
  end
end
