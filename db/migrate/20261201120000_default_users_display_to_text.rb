# New users start in the text view. Existing users keep their saved choice.
class DefaultUsersDisplayToText < ActiveRecord::Migration[7.1]
  def change
    change_column_default :users, :default_display, from: "image", to: "text"
  end
end
