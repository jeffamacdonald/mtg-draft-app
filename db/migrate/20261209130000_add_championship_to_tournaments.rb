class AddChampionshipToTournaments < ActiveRecord::Migration[7.1]
  def change
    add_column :tournaments, :championship, :boolean, default: false, null: false
  end
end
