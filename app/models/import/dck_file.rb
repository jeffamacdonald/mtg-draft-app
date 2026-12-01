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
      scryfall_cards.each do |scryfall_card|
        next if ::Card.where(name: scryfall_card.name).exists?

        scryfall_card.create_card!
      end
    end

    def create_cube_cards!(scryfall_cards)
      scryfall_cards.each do |scryfall_card|
        existing_card = ::Card.find_by(name: scryfall_card.name)
        scryfall_card.count.times do
          CubeCard.create!(
            cube: cube,
            card: existing_card,
            count: scryfall_card.count,
            custom_image: scryfall_card.image_uri,
            custom_cmc: existing_card.cmc,
            custom_color_identity: existing_card.color_identity.color_identities,
            custom_set: scryfall_card.set
          )
        end
      end
    end
  end
end
