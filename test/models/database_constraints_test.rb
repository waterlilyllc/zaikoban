require "test_helper"

# バリデーションを回避した書き込みでも DB 制約で不整合を防げることを確認する
class DatabaseConstraintsTest < ActiveSupport::TestCase
  fixtures :all

  test "items.name の NOT NULL 制約" do
    assert_raises(ActiveRecord::NotNullViolation) do
      items(:milk).update_column(:name, nil)
    end
  end

  test "items.name の一意制約" do
    assert_raises(ActiveRecord::RecordNotUnique) do
      items(:rice).update_column(:name, items(:milk).name)
    end
  end

  test "items.low_stock_threshold の CHECK 制約" do
    assert_check_violation do
      items(:milk).update_column(:low_stock_threshold, -1)
    end
  end

  test "stocks.quantity の CHECK 制約" do
    assert_check_violation do
      stocks(:milk_fridge_new).update_column(:quantity, -1)
    end
  end

  test "boxes の (location_id, name) 一意制約" do
    box = boxes(:pantry_food_box)
    assert_raises(ActiveRecord::RecordNotUnique) do
      Box.new(location: box.location, name: box.name).save!(validate: false)
    end
  end

  test "在庫が紐づく場所は外部キー制約で削除できない" do
    assert_raises(ActiveRecord::InvalidForeignKey) do
      locations(:fridge).delete
    end
  end

  test "アイテムを delete しても在庫は ON DELETE CASCADE で消える" do
    item = items(:milk)
    ShoppingListItem.where(item: item).delete_all
    assert_difference "Stock.count", -2 do
      item.delete
    end
  end

  test "アイテムを delete すると買い物項目は ON DELETE SET NULL で残る" do
    entry = shopping_list_items(:milk_to_buy)
    items(:milk).delete
    assert_nil entry.reload.item_id
  end

  test "同一アイテムの未購入買い物項目は部分一意インデックスで重複できない" do
    assert_raises(ActiveRecord::RecordNotUnique) do
      ShoppingListItem.new(item: items(:milk), name: "牛乳").save!(validate: false)
    end
  end

  test "shopping_list_items.quantity の CHECK 制約" do
    assert_check_violation do
      shopping_list_items(:milk_to_buy).update_column(:quantity, 0)
    end
  end

  private

  # Rails 7.1 には ActiveRecord::CheckViolation が無いため、PG 例外の原因で判定する
  def assert_check_violation(&block)
    error = assert_raises(ActiveRecord::StatementInvalid, &block)
    assert_kind_of PG::CheckViolation, error.cause
  end
end
