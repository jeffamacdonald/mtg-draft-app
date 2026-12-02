require "rails_helper"

RSpec.describe CubeCardTextColumnsComponent, type: :component do
  include ViewComponent::TestHelpers

  let(:cube) { create :cube }
  let(:context) { MagicCardContext.for_cube(cube: cube, text_only: true, image_size: "md") }
  let!(:swords) { create(:cube_card, cube: cube, card: create(:card, name: "Swords to Plowshares")) }
  let!(:wasteland) { create(:cube_card, cube: cube, card: create(:card, name: "Wasteland")) }
  # Loaded as the cube page does, so each card carries its name
  let(:loaded) { cube.cube_cards.for_display.sorted.index_by(&:id) }
  let(:sections) do
    [
      Cube::Display::Section.new(title: "White", cards: [ loaded[swords.id] ]),
      Cube::Display::Section.new(title: "Land", cards: [ loaded[wasteland.id] ])
    ]
  end

  it "renders a titled column per section with one card name each" do
    rendered = render_inline(described_class.new(cube_sections: sections, context: context))

    expect(rendered.css(".card-header").map { |node| node.text.strip }).to eq(%w[White Land])
    expect(rendered.css(".card-body").map { |node| node.text.squish }).to eq([ "Swords to Plowshares", "Wasteland" ])
    expect(rendered.css(".row > .col-lg").size).to eq(2)
  end
end
