class AddRoundClockEndsAtToTournaments < ActiveRecord::Migration[7.1]
  def change
    add_column :tournaments, :round_clock_ends_at, :datetime
  end
end
