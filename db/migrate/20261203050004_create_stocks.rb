class CreateStocks < ActiveRecord::Migration[7.1]
  def change
    create_table :stocks do |t|
      t.references :item, null: false, foreign_key: { on_delete: :cascade }
      t.references :location, foreign_key: true
      t.references :box, foreign_key: true
      t.decimal :quantity, precision: 10, scale: 2, null: false, default: 0
      t.date :expires_on

      t.timestamps

      t.check_constraint "quantity >= 0", name: "stocks_quantity_non_negative"
    end
    add_index :stocks, :expires_on
  end
end
