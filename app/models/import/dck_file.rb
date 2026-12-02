module Import
  class DckFile
    attr_reader :import_cards, :cube, :errors, :summary

    def initialize(import_cards, cube)
      @import_cards = import_cards
      @cube = cube
      @errors = []
      @summary = { added: 0, restored: 0, archived: 0 }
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

    # Brings an existing cube in line with the file, matching copies by card name: missing
    # copies are added, archived copies that are listed again are restored (and every matched
    # copy takes the file's printing), and active copies the file no longer lists are archived.
    def sync
      scryfall_cards, @errors = scryfall_data(import_cards)
      return false if errors.any?

      create_new_cards!(scryfall_cards)
      sync_cube_cards!(scryfall_cards)
      true
    end

    private

    def sync_cube_cards!(scryfall_cards)
      named_cards = cards_by_name(scryfall_cards)
      cards = named_cards.values.index_by(&:id)
      by_card_id = named_cards.transform_values(&:id)
      wanted = scryfall_cards.group_by { |scryfall_card| by_card_id.fetch(scryfall_card.name) }
        .transform_values { |group| group.flat_map { |scryfall_card| [ scryfall_card ] * scryfall_card.count } }
      existing = cube.cube_cards.group_by(&:card_id).transform_values { |copies| copies.sort_by { |copy| copy.soft_delete ? 1 : 0 } }
      new_rows, archive_ids = [], []

      wanted.each do |card_id, copies|
        have = existing.delete(card_id) || []
        copies.each_with_index do |scryfall_card, index|
          if have[index]
            refresh_cube_card!(have[index], scryfall_card)
          else
            new_rows << cube_card_row(scryfall_card, cards.fetch(card_id))
          end
        end
        archive_ids += have.drop(copies.size).reject(&:soft_delete).map(&:id)
      end
      existing.each_value { |leftover| archive_ids += leftover.reject(&:soft_delete).map(&:id) }

      CubeCard.insert_all!(new_rows) if new_rows.any?
      CubeCard.where(id: archive_ids).update_all(soft_delete: true) if archive_ids.any?
      @summary = summary.merge(added: summary[:added] + new_rows.size, archived: archive_ids.size)
    end

    def refresh_cube_card!(cube_card, scryfall_card)
      @summary[:restored] += 1 if cube_card.soft_delete
      cube_card.update!(soft_delete: false, custom_image: scryfall_card.image_uri, custom_set: scryfall_card.set)
    end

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

      ::Card.insert_all!(new_cards.map(&:card_attributes))
    end

    # One row per copy, so that each copy can be drafted
    def create_cube_cards!(scryfall_cards)
      cards = cards_by_name(scryfall_cards)
      rows = scryfall_cards.flat_map do |scryfall_card|
        card = cards.fetch(scryfall_card.name)
        [ cube_card_row(scryfall_card, card) ] * scryfall_card.count
      end
      CubeCard.insert_all!(rows) if rows.any?
    end

    def cube_card_row(scryfall_card, card)
      {
        cube_id: cube.id,
        card_id: card.id,
        custom_image: scryfall_card.image_uri,
        custom_cmc: card.cmc,
        custom_color_identity: card.color_identity.color_identities,
        custom_set: scryfall_card.set
      }
    end

    def cards_by_name(scryfall_cards)
      ::Card.where(name: scryfall_cards.map(&:name)).index_by(&:name)
    end
  end
end
