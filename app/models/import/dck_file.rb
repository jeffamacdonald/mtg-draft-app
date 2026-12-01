module Import
  class DckFile
    attr_reader :import_cards, :cube, :errors

    def initialize(import_cards, cube)
      @import_cards = import_cards
      @cube = cube
      @errors = []
    end

    # Every line is looked up on Scryfall so each cube card gets the image of the exact
    # printing in the file. Card records are shared by name and reused.
    def import
      scryfall_cards, @errors = scryfall_data(import_cards)
      if errors.empty?
        create_new_cards!(scryfall_cards)
        create_cube_cards!(scryfall_cards)
        true
      else
        false
      end
    end

    private

    def scryfall_data(cards_to_import)
      client_cards, client_errors = [], []
      cards_to_import.each_slice(75) do |group|
        scryfall_cards, scryfall_errors = Clients::Scryfall.new.get_card_list(group)
        client_cards += scryfall_cards
        client_errors += scryfall_errors
      end
      [client_cards, client_errors]
    end

    def create_new_cards!(scryfall_cards)
      existing_names = cards_by_name(scryfall_cards).keys.to_set
      new_cards = scryfall_cards.uniq(&:name).reject { |scryfall_card| existing_names.include?(scryfall_card.name) }
      return if new_cards.empty?

      # Building a Card first casts Scryfall's values (a "*" power, say) as saving one would
      ::Card.insert_all!(new_cards.map { |scryfall_card|
        ::Card.new(scryfall_card.card_attributes).attributes.except("id", "created_at", "updated_at")
      })
    end

    # One row per copy, so that each copy can be drafted
    def create_cube_cards!(scryfall_cards)
      cards = cards_by_name(scryfall_cards)
      rows = scryfall_cards.flat_map do |scryfall_card|
        card = cards.fetch(scryfall_card.name)
        row = {
          cube_id: cube.id,
          card_id: card.id,
          count: scryfall_card.count,
          custom_image: scryfall_card.image_uri,
          custom_cmc: card.cmc,
          custom_color_identity: card.color_identity.color_identities,
          custom_set: scryfall_card.set
        }
        [ row ] * scryfall_card.count
      end
      CubeCard.insert_all!(rows) if rows.any?
    end

    def cards_by_name(scryfall_cards)
      ::Card.where(name: scryfall_cards.map(&:name)).index_by(&:name)
    end
  end
end
