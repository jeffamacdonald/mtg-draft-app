class AddSoftDeleteToCubes < ActiveRecord::Migration[7.1]
  def change
    add_column :cubes, :soft_delete, :boolean, default: false, null: false
  end
end
