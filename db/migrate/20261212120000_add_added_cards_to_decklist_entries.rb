class AddAddedCardsToDecklistEntries < ActiveRecord::Migration[7.1]
  def change
    change_column_null :decklist_entries, :cube_card_id, true
    add_reference :decklist_entries, :card, type: :uuid, foreign_key: true
    add_column :decklist_entries, :source, :string, null: false, default: "placed"
  end
end
