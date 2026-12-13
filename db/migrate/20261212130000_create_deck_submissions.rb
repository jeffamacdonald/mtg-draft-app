class CreateDeckSubmissions < ActiveRecord::Migration[7.1]
  def change
    create_table :deck_submissions, id: :uuid do |t|
      t.references :draft_participant, type: :uuid, null: false, foreign_key: true, index: { unique: true }
      t.references :submitted_by, type: :uuid, null: false, foreign_key: { to_table: :users }
      t.timestamps
    end

    create_table :deck_submission_entries, id: :uuid do |t|
      t.references :deck_submission, type: :uuid, null: false, foreign_key: true
      t.references :cube_card, type: :uuid, foreign_key: true
      t.references :card, type: :uuid, foreign_key: true
      t.string :zone, null: false
      t.integer :position, null: false, default: 0
      t.timestamps
    end
  end
end
