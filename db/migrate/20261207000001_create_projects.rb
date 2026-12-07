# frozen_string_literal: true

class CreateProjects < ActiveRecord::Migration[8.1]
  def change
    create_table :projects do |t|
      t.string :full_name, null: false, comment: "GitHub owner/repository, e.g. rails/rails"
      t.string :etag
      t.datetime :last_synced_at
      t.datetime :rate_limited_until
      t.string :sync_error

      t.timestamps
    end

    add_index :projects, :full_name, unique: true
  end
end
