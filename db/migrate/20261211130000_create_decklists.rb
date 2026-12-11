class CreateDecklists < ActiveRecord::Migration[7.1]
  def change
    create_table :decklists, id: :uuid do |t|
      t.references :draft_participant, type: :uuid, null: false, foreign_key: true
      t.references :user, type: :uuid, null: false, foreign_key: true
      t.timestamps
    end
    add_index :decklists, [:draft_participant_id, :user_id], unique: true

    create_table :decklist_entries, id: :uuid do |t|
      t.references :decklist, type: :uuid, null: false, foreign_key: true
      t.references :cube_card, type: :uuid, null: false, foreign_key: true
      t.string :zone, null: false
      t.integer :column, null: false, default: 0
      t.integer :position, null: false, default: 0
      t.timestamps
    end
    add_index :decklist_entries, [:decklist_id, :cube_card_id], unique: true
  end
end
