class AddPositionToTournamentMatches < ActiveRecord::Migration[7.1]
  def change
    add_column :tournament_matches, :position, :integer
  end
end
