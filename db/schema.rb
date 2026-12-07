# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_07_000005) do
  create_table "feature_requests", force: :cascade do |t|
    t.string "title", null: false
    t.text "description"
    t.integer "votes_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "project_id", null: false
    t.index ["project_id"], name: "index_feature_requests_on_project_id"
  end

  create_table "projects", force: :cascade do |t|
    t.string "full_name", null: false
    t.string "etag"
    t.datetime "last_synced_at"
    t.datetime "rate_limited_until"
    t.string "sync_error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["full_name"], name: "index_projects_on_full_name", unique: true
  end

  create_table "releases", force: :cascade do |t|
    t.integer "project_id", null: false
    t.bigint "github_id", null: false
    t.string "tag", null: false
    t.string "name"
    t.string "url"
    t.datetime "published_at"
    t.text "body"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["project_id", "github_id"], name: "index_releases_on_project_id_and_github_id", unique: true
    t.index ["project_id", "published_at"], name: "index_releases_on_project_id_and_published_at"
    t.index ["project_id"], name: "index_releases_on_project_id"
  end

  create_table "votes", force: :cascade do |t|
    t.integer "feature_request_id", null: false
    t.string "visitor_token", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["feature_request_id", "visitor_token"], name: "index_votes_on_feature_request_id_and_visitor_token", unique: true
    t.index ["feature_request_id"], name: "index_votes_on_feature_request_id"
  end

  add_foreign_key "feature_requests", "projects"
  add_foreign_key "releases", "projects"
  add_foreign_key "votes", "feature_requests"
end
