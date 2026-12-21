class CreateDraftDates < ActiveRecord::Migration[7.1]
  def change
    create_table :draft_dates, id: :uuid do |t|
      t.references :draft, type: :uuid, null: false, foreign_key: true
      t.date :date, null: false
      t.timestamps
    end
    add_index :draft_dates, [:draft_id, :date], unique: true

    create_table :draft_date_responses, id: :uuid do |t|
      t.references :draft_date, type: :uuid, null: false, foreign_key: true
      t.references :user, type: :uuid, null: false, foreign_key: true
      t.string :response, null: false
      t.timestamps
    end
    add_index :draft_date_responses, [:draft_date_id, :user_id], unique: true
  end
end
