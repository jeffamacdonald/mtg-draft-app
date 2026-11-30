# Puts draft_id on picks so they can be queried without joining through participants, and
# so the database guarantees a card and a pick number appear only once per draft.
# Fails (and rolls back) if existing data already breaks either rule.
class AddDraftIdToParticipantPicks < ActiveRecord::Migration[7.1]
  def up
    add_column :participant_picks, :draft_id, :uuid

    execute <<~SQL
      UPDATE participant_picks
      SET draft_id = draft_participants.draft_id
      FROM draft_participants
      WHERE draft_participants.id = participant_picks.draft_participant_id
    SQL

    change_column_null :participant_picks, :draft_id, false
    add_foreign_key :participant_picks, :drafts
    # Empty picks don't conflict: NULL cube_card_ids are distinct from each other
    add_index :participant_picks, [ :draft_id, :cube_card_id ], unique: true
    add_index :participant_picks, [ :draft_id, :pick_number ], unique: true
  end

  def down
    remove_foreign_key :participant_picks, :drafts
    remove_column :participant_picks, :draft_id # also drops its indexes
  end
end
