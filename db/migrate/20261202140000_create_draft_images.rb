class CreateDraftImages < ActiveRecord::Migration[7.1]
  def change
    # Integer ids, because the existing active_storage_attachments.record_id is a bigint
    create_table :draft_images do |t|
      t.references :draft, type: :uuid, null: false, foreign_key: true
      t.references :participant_pick, type: :uuid, null: false, foreign_key: true
      t.integer :offset_x, null: false, default: 0
      t.integer :offset_y, null: false, default: 0
      t.integer :width, null: false, default: 240
      t.timestamps
    end
  end
end
