require 'faraday'
require 'cgi'

module Clients
  class Scryfall
    BASE_URL = "https://api.scryfall.com"

    def initialize
      @client = Faraday.new BASE_URL do |faraday|
        faraday.use Faraday::Response::RaiseError
        faraday.response :json, :parser_options => { :symbolize_names => true }
      end
    end

    def get_card(name, set = nil)
      @client.headers['Content-Type'] = 'application/x-www-form-urlencoded'
      response = @client.get("/cards/named?exact=#{card_params(name, set)}")
      CardSanitizer.call(response.body, Import::Card.new(name:, set:))
    end

    def get_card_list(import_cards)
      @client.headers['Content-Type'] = 'application/json'
      response = @client.post("/cards/collection", card_list_params(import_cards).to_json)
      sanitize_list(response.body, import_cards)
    end

    private

    # Works through the requested lines, not the results, so each keeps its own count
    def sanitize_list(response_body, card_list)
      scryfall_cards, errors = [], []
      card_list.each do |import_card|
        card_data = response_body[:data].find { |data| matches?(data, import_card) }
        if card_data
          # The sanitizer rewrites fields, and another line may need the original
          scryfall_cards << CardSanitizer.call(card_data.dup, import_card)
        else
          errors << "#{describe(import_card)} was not found."
        end
      end
      [scryfall_cards, errors]
    end

    def matches?(card_data, import_card)
      return false unless card_data[:set].to_s.casecmp?(import_card.set)
      if import_card.collector_number
        return false unless card_data[:collector_number].to_s.casecmp?(import_card.collector_number)
      end

      names_for(card_data).any? { |name| comparable_name(name) == comparable_name(import_card.name) }
    end

    # A line may name a double-faced card in full or by one face, and may use the alternate
    # name printed on some versions (Scryfall's "flavor name")
    def names_for(card_data)
      names = [ card_data[:name], *card_data[:name].split(" // ") ]
      flavor_names = [ card_data, *card_data[:card_faces] ].filter_map { |data| data[:flavor_name] }
      names + flavor_names
    end

    def comparable_name(name)
      ActiveSupport::Inflector.transliterate(name).downcase
    end

    def describe(import_card)
      return import_card.name unless import_card.collector_number

      "#{import_card.name} [#{import_card.set}:#{import_card.collector_number}]"
    end

    def card_params(name, set)
      encoded_name = CGI.escape name
      params = set.nil? ? encoded_name : encoded_name + "&set=#{set}"
    end

    def card_list_params(import_cards)
      {
        identifiers: import_cards.map { |card| identifier(card) }
      }
    end

    # Set and collector number pick out one printing; a name and set leave it to Scryfall
    def identifier(card)
      return { set: card.set, collector_number: card.collector_number } if card.collector_number

      { name: parsed_card_name(card.name), set: card.set }
    end

    def parsed_card_name(card_name)
      if card_name.include? "//"
        card_name.split("//").first
      else
        card_name
      end
    end
  end
end
