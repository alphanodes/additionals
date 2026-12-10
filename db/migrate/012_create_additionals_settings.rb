# frozen_string_literal: true

# Settings of plugins, one row per setting instead of one hash per plugin
class CreateAdditionalsSettings < ActiveRecord::Migration[7.2]
  def change
    create_table :additionals_settings do |t|
      t.string :plugin, null: false
      t.string :name, null: false
      # as large as the settings of Redmine, MySQL only: text of PostgreSQL has no limit
      t.text :value, limit: (16.megabytes if Redmine::Database.mysql?)
      t.references :user, type: :integer, index: true, foreign_key: { on_delete: :nullify }
      t.timestamps
    end

    add_index :additionals_settings, %i[plugin name], unique: true
  end
end
