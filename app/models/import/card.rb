module Import
  class Card < Struct.new(:count, :set, :collector_number, :name, keyword_init: true)
  end
end
