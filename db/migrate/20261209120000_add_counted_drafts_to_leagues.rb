class AddCountedDraftsToLeagues < ActiveRecord::Migration[7.1]
  def change
    add_column :leagues, :counted_drafts, :integer
  end
end
