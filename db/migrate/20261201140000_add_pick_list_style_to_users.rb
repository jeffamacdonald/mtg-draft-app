class AddPickListStyleToUsers < ActiveRecord::Migration[7.1]
  def change
    add_column :users, :pick_list_style, :string, null: false, default: "classic"
  end
end
