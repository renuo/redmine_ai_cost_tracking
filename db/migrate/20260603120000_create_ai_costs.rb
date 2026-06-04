# frozen_string_literal: true

# Migration version 7.2 (not 8.x) so it loads on the oldest supported Redmine (6.0 → Rails 7.2)
# as well as newer ones (Redmine 6.1+/master → Rails 8.x, which still accepts 7.2).
class CreateAiCosts < ActiveRecord::Migration[7.2]
  def change
    create_table :ai_costs do |t|
      t.references :project, null: false, foreign_key: true
      t.references :issue, foreign_key: true
      t.references :user, null: false, foreign_key: { to_table: :users }
      t.references :author, null: false, foreign_key: { to_table: :users }
      t.integer :amount_cents, null: false, default: 0
      t.string :comments, limit: 1024
      t.date :spent_on, null: false
      # tyear/tmonth/tweek mirror TimeEntry so the report can pivot bookings by period cheaply.
      t.integer :tyear
      t.integer :tmonth
      t.integer :tweek
      t.timestamps
    end

    add_index :ai_costs, :spent_on
  end
end
