class CreateTournaments < ActiveRecord::Migration[7.1]
  def change
    create_table :tournaments, id: :uuid do |t|
      t.references :draft, type: :uuid, null: false, foreign_key: true, index: { unique: true }
      t.string :kind, null: false
      t.string :status, null: false, default: "active"
      t.integer :swiss_rounds
      t.integer :cut_size
      t.timestamps
    end
    add_index :tournaments, :status

    create_table :tournament_players, id: :uuid do |t|
      t.references :tournament, type: :uuid, null: false, foreign_key: true
      t.references :draft_participant, type: :uuid, null: false, foreign_key: true
      t.boolean :dropped, null: false, default: false
      t.integer :seed
      t.timestamps
    end
    add_index :tournament_players, [ :tournament_id, :draft_participant_id ], unique: true

    create_table :tournament_rounds, id: :uuid do |t|
      t.references :tournament, type: :uuid, null: false, foreign_key: true
      t.integer :number, null: false
      t.string :stage, null: false
      t.timestamps
    end
    add_index :tournament_rounds, [ :tournament_id, :number ], unique: true

    create_table :tournament_matches, id: :uuid do |t|
      t.references :tournament_round, type: :uuid, null: false, foreign_key: true
      t.references :player1, type: :uuid, null: false, foreign_key: { to_table: :tournament_players }
      t.references :player2, type: :uuid, foreign_key: { to_table: :tournament_players }
      t.integer :player1_wins, null: false, default: 0
      t.integer :player2_wins, null: false, default: 0
      t.integer :draws, null: false, default: 0
      t.datetime :reported_at
      t.timestamps
    end
  end
end
