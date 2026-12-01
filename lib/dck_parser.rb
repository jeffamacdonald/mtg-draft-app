class DckParser
  attr_reader :dck_file
  attr_accessor :import_cards, :invalid_records

  def initialize(dck_file)
    @dck_file = dck_file
    @import_cards = []
    @invalid_records = []
  end

  def call
    parse_file
    [import_cards, invalid_records]
  end

  private

  def parse_file
    open_file_content.each.with_index(1) do |line, line_number|
      next if line.strip.empty?

      count, set, collector_number, name = split_line(line)
      next add_unreadable_line(line, line_number) if set.nil?

      validate_name(name)
      validate_count(count&.to_i, name)
      validate_set(set, name)

      if valid?(name)
        import_cards << Import::Card.new(
          count: count&.to_i,
          set: set,
          collector_number: collector_number,
          name: parse_name(name)
        )
      end
    end
  end

  def split_line(line)
    initial_split = line.gsub("\n","").gsub("\r","").split(Regexp.union([' [','] ']))
    set, collector_number = initial_split[1]&.split(":")
    [ initial_split[0], set, collector_number, initial_split[2] ]
  end

  def add_unreadable_line(line, line_number)
    invalid_records << Import::InvalidRecord.new(
      name: "Line #{line_number}",
      error_message: "Could not be read: \"#{line.strip}\"")
  end

  def valid?(name)
    name.present? && invalid_records.none? { |record| record.name == name }
  end

  def validate_name(name)
    if name.blank?
      invalid_records << Import::InvalidRecord.new(
        name: "N/A",
        error_message: "Unknown card, name is blank")
    end
  end

  def validate_count(count, name)
    if count.blank? || count < 1
      invalid_records << Import::InvalidRecord.new(
        name: "#{name || "N/A"}",
        error_message: "Count Invalid"
      )
    end
  end

  def validate_set(set, name)
    if set.blank? || !set.length.between?(3,5)
      invalid_records << Import::InvalidRecord.new(
        name: "#{name || "N/A"}",
        error_message: "Set Invalid"
      )
    end
  end

  def parse_name(name)
    if name&.include?("//") && !name&.include?(" // ")
      name.gsub("//", " // ")
    else
      name
    end
  end

  def open_file_content
    raise "No file attached" if dck_file.blank?

    # Read into memory; the upload isn't kept. Uploads arrive as binary, and card names
    # can have accented characters.
    dck_file.read.force_encoding(Encoding::UTF_8).each_line
  end
end
