class CreateShoppingListItems < ActiveRecord::Migration[7.1]
  def change
    create_table :shopping_list_items do |t|
      t.references :item, foreign_key: { on_delete: :nullify }
      t.string :name, null: false
      t.decimal :quantity, precision: 10, scale: 2
      t.datetime :purchased_at

      t.timestamps

      t.check_constraint "quantity IS NULL OR quantity > 0", name: "shopping_list_items_quantity_positive"
    end
    add_index :shopping_list_items, :purchased_at
    # 1 アイテムにつき未購入の買い物項目は高々 1 件
    add_index :shopping_list_items, :item_id, unique: true,
              where: "purchased_at IS NULL AND item_id IS NOT NULL",
              name: "index_shopping_list_items_on_item_id_unpurchased"
  end
end
