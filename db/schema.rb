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

ActiveRecord::Schema[7.1].define(version: 2026_12_03_050005) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "plpgsql"

  create_table "boxes", force: :cascade do |t|
    t.bigint "location_id", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["location_id", "name"], name: "index_boxes_on_location_id_and_name", unique: true
  end

  create_table "items", force: :cascade do |t|
    t.string "name", null: false
    t.string "category", default: "other", null: false
    t.string "unit"
    t.text "note"
    t.decimal "low_stock_threshold", precision: 10, scale: 2
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_items_on_category"
    t.index ["name"], name: "index_items_on_name", unique: true
    t.check_constraint "low_stock_threshold >= 0::numeric", name: "items_low_stock_threshold_non_negative"
  end

  create_table "locations", force: :cascade do |t|
    t.string "name", null: false
    t.string "icon"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_locations_on_name", unique: true
  end

  create_table "shopping_list_items", force: :cascade do |t|
    t.bigint "item_id"
    t.string "name", null: false
    t.decimal "quantity", precision: 10, scale: 2
    t.datetime "purchased_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["item_id"], name: "index_shopping_list_items_on_item_id"
    t.index ["item_id"], name: "index_shopping_list_items_on_item_id_unpurchased", unique: true, where: "((purchased_at IS NULL) AND (item_id IS NOT NULL))"
    t.index ["purchased_at"], name: "index_shopping_list_items_on_purchased_at"
    t.check_constraint "quantity IS NULL OR quantity > 0::numeric", name: "shopping_list_items_quantity_positive"
  end

  create_table "stocks", force: :cascade do |t|
    t.bigint "item_id", null: false
    t.bigint "location_id"
    t.bigint "box_id"
    t.decimal "quantity", precision: 10, scale: 2, default: "0.0", null: false
    t.date "expires_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["box_id"], name: "index_stocks_on_box_id"
    t.index ["expires_on"], name: "index_stocks_on_expires_on"
    t.index ["item_id"], name: "index_stocks_on_item_id"
    t.index ["location_id"], name: "index_stocks_on_location_id"
    t.check_constraint "quantity >= 0::numeric", name: "stocks_quantity_non_negative"
  end

  add_foreign_key "boxes", "locations"
  add_foreign_key "shopping_list_items", "items", on_delete: :nullify
  add_foreign_key "stocks", "boxes"
  add_foreign_key "stocks", "items", on_delete: :cascade
  add_foreign_key "stocks", "locations"
end
