# frozen_string_literal: true

module Decklists
  # Counts for a set of cards (cube cards, or basic land decklist entries): cmc curve, cards and
  # mana symbols per color, and card types. Lands are left out of the curve and average cmc.
  class Metrics
    COLORS = %w[W U B R G].freeze
    TYPES = %w[Creature Instant Sorcery Artifact Enchantment Planeswalker Land].freeze
    LAST_CMC = 7

    Fact = Struct.new(:cmc, :colors, :type_line, :cost) do
      def faces
        type_line.split(" // ").map { |face| face.split(" — ").first }
      end

      def land?
        faces.first.include?("Land")
      end

      def creature?
        faces.first.include?("Creature")
      end
    end
    Result = Struct.new(:total, :lands, :average_cmc, :curve, :colors, :pips, :types, keyword_init: true)

    def self.call(items:)
      new(items:).call
    end

    def initialize(items:)
      @facts = items.map { |item| fact_for(item) }
    end

    def call
      spells = facts.reject(&:land?)
      Result.new(
        total: facts.size,
        lands: facts.size - spells.size,
        average_cmc: spells.empty? ? nil : (spells.sum(&:cmc).to_f / spells.size).round(2),
        curve: curve(spells),
        colors: colors,
        pips: pips,
        types: TYPES.index_with { |type| facts.count { |fact| fact.faces.any? { |face| face.include?(type) } } }
      )
    end

    private

    attr_reader :facts

    def fact_for(item)
      if item.is_a?(CubeCard)
        Fact.new(item.custom_cmc.to_i, item.custom_color_identity, item.card.type_line, item.card.cost.to_s)
      else
        Fact.new(item.card.cmc, item.card.color_identity.color_identities, item.card.type_line, item.card.cost.to_s)
      end
    end

    # One { creature:, other: } per cmc 0 to 7+
    def curve(spells)
      curve = Array.new(LAST_CMC + 1) { { creature: 0, other: 0 } }
      spells.each { |fact| curve[[ fact.cmc, LAST_CMC ].min][fact.creature? ? :creature : :other] += 1 }
      curve
    end

    # Cards of each color (a multicolor card counts in each of its colors), plus the others
    def colors
      counts = COLORS.index_with { |color| facts.count { |fact| fact.colors.include?(color) } }
      counts.merge(
        "Colorless" => facts.count { |fact| fact.colors == [ "C" ] },
        "Multicolor" => facts.count { |fact| (fact.colors & COLORS).size > 1 },
        "Land" => facts.count(&:land?)
      )
    end

    # Colored mana symbols in costs. A hybrid symbol like {W/U} counts toward both colors.
    def pips
      counts = COLORS.index_with { 0 }
      facts.each do |fact|
        fact.cost.scan(/\{([^}]+)\}/).flatten.flat_map { |symbol| symbol.split("/") }.each do |part|
          counts[part] += 1 if counts.key?(part)
        end
      end
      counts
    end
  end
end
