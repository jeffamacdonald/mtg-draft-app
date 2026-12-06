class CreateLeagues < ActiveRecord::Migration[7.1]
  def change
    create_table :leagues, id: :uuid do |t|
      t.string :name, null: false
      t.timestamps
    end
    add_index :leagues, :name, unique: true

    add_reference :drafts, :league, type: :uuid, foreign_key: true
  end
end
