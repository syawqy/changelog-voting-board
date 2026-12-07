# frozen_string_literal: true

class CreateVotes < ActiveRecord::Migration[8.1]
  def change
    create_table :votes do |t|
      t.references :feature_request, null: false, foreign_key: true
      t.string :visitor_token, null: false

      t.timestamps
    end

    # One vote per visitor per feature request.
    add_index :votes, [ :feature_request_id, :visitor_token ], unique: true
  end
end
