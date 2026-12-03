class CreateItems < ActiveRecord::Migration[7.1]
  def change
    create_table :items do |t|
      t.string :name, null: false
      t.string :category, null: false, default: "other"
      t.string :unit
      t.text :note
      t.decimal :low_stock_threshold, precision: 10, scale: 2

      t.timestamps

      t.check_constraint "low_stock_threshold >= 0", name: "items_low_stock_threshold_non_negative"
    end
    add_index :items, :name, unique: true
    add_index :items, :category
  end
end
