class AddSurrogateToTournamentPlayers < ActiveRecord::Migration[7.1]
  def change
    add_reference :tournament_players, :surrogate, type: :uuid, foreign_key: { to_table: :users }
  end
end
