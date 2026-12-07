# frozen_string_literal: true

class CreateReleases < ActiveRecord::Migration[8.1]
  def change
    create_table :releases do |t|
      t.references :project, null: false, foreign_key: true
      t.bigint :github_id, null: false
      t.string :tag, null: false
      t.string :name
      t.string :url
      t.datetime :published_at
      t.text :body

      t.timestamps
    end

    add_index :releases, [ :project_id, :github_id ], unique: true
    add_index :releases, [ :project_id, :published_at ]
  end
end
