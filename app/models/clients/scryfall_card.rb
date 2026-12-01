module Clients
  class ScryfallCard < Struct.new(:count, :name, :layout, :scryfall_uri, :image_uri, :mana_cost, :cmc, :type_line, :oracle_text, :color_identity, :set, :power, :toughness, keyword_init: true)

    def card_attributes
      {
        name: name,
        cost: mana_cost,
        cmc: cmc&.to_i,
        card_text: oracle_text,
        layout: layout,
        # Values such as "*" and "1+*" count as 0 and 1
        power: power&.to_i,
        toughness: toughness&.to_i,
        default_image: image_uri,
        scryfall_uri: scryfall_uri,
        color_identity: parse_color_identity,
        default_set: set,
        type_line: type_line
      }
    end

    private

    def parse_color_identity
      if type_line.include? "Land"
        ['L']
      elsif color_identity.blank?
        ['C']
      else
        color_identity
      end
    end
  end
end
