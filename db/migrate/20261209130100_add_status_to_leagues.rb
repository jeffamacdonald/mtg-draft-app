class AddStatusToLeagues < ActiveRecord::Migration[7.1]
  def change
    add_column :leagues, :status, :string, default: "active", null: false
  end
end
