# Drops two unused columns and five indexes that other indexes already cover, and stops
# drafts.transfers_allowed being empty. Rolling back restores the columns, not their data.
class CleanUpDataModel < ActiveRecord::Migration[7.1]
  def change
    remove_foreign_key :draft_participants, :users, column: :surrogate_user_id
    remove_index :draft_participants, :surrogate_user_id, name: "index_draft_participants_on_surrogate_user_id"
    remove_column :draft_participants, :surrogate_user_id, :uuid

    # Copies are stored as one row each. The default lets a rollback fill existing rows.
    remove_column :cube_cards, :count, :integer, null: false, default: 1

    change_column_default :drafts, :transfers_allowed, from: nil, to: false
    change_column_null :drafts, :transfers_allowed, false, false

    remove_index :cube_cards, :cube_id, name: "index_cube_cards_on_cube_id"
    remove_index :draft_participants, :draft_id, name: "index_draft_participants_on_draft_id"
    remove_index :draft_participants, [ :draft_id, :draft_position, :skipped ],
      name: "index_draft_participants_on_draft_position_skipped"
    remove_index :participant_picks, :draft_participant_id, name: "index_participant_picks_on_draft_participant_id"
    remove_index :participant_picks, [ :cube_card_id, :round ], name: "index_participant_picks_on_card_and_round"
  end
end
