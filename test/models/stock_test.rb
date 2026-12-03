require "test_helper"

class StockTest < ActiveSupport::TestCase
  fixtures :all

  # --- 属性・バリデーション -------------------------------------------------

  test "アイテムと数量があれば有効（場所・箱・期限は任意）" do
    assert Stock.new(item: items(:rice), quantity: 5).valid?
  end

  test "アイテムが無ければ無効" do
    stock = Stock.new(quantity: 1)
    assert_not stock.valid?
    assert_includes stock.errors.attribute_names, :item
  end

  test "数量が空なら無効" do
    stock = Stock.new(item: items(:rice), quantity: nil)
    assert_not stock.valid?
    assert_includes stock.errors.attribute_names, :quantity
  end

  test "数量が負なら無効" do
    stock = Stock.new(item: items(:rice), quantity: -0.25)
    assert_not stock.valid?
    assert_includes stock.errors.attribute_names, :quantity
  end

  test "数量 0 は有効" do
    assert Stock.new(item: items(:rice), quantity: 0).valid?
  end

  test "端数の数量を保持できる" do
    stock = Stock.create!(item: items(:rice), quantity: 0.25)
    assert_equal BigDecimal("0.25"), stock.reload.quantity
  end

  test "期限・場所・箱を保持できる" do
    box = boxes(:pantry_food_box)
    stock = Stock.create!(item: items(:rice), quantity: 2, expires_on: Date.new(2027, 1, 31),
                          location: box.location, box: box)
    stock.reload
    assert_equal Date.new(2027, 1, 31), stock.expires_on
    assert_equal locations(:pantry), stock.location
    assert_equal box, stock.box
  end

  test "箱だけ指定すると箱の場所を補完する" do
    box = boxes(:pantry_food_box)
    stock = Stock.create!(item: items(:rice), quantity: 1, box: box)
    assert_equal box.location, stock.location
  end

  test "箱が指定した場所に属していなければ無効" do
    stock = Stock.new(item: items(:rice), quantity: 1,
                      location: locations(:fridge), box: boxes(:pantry_food_box))
    assert_not stock.valid?
    assert_includes stock.errors.attribute_names, :box
  end

  # --- 関連・削除時挙動 -----------------------------------------------------

  test "アイテムは複数の在庫を持つ" do
    assert_equal 2, items(:milk).stocks.count
  end

  test "アイテムを削除すると在庫も削除される" do
    item = items(:milk)
    assert_difference "Stock.count", -item.stocks.count do
      item.destroy!
    end
  end

  test "在庫が紐づく場所は削除できない" do
    location = locations(:fridge)
    assert_no_difference "Location.count" do
      assert_not location.destroy
    end
    assert_not_empty location.errors[:base]
  end

  test "在庫が紐づく箱は削除できない" do
    box = boxes(:closet_disaster_box)
    assert_no_difference "Box.count" do
      assert_not box.destroy
    end
    assert_not_empty box.errors[:base]
  end

  test "在庫の無い箱は削除できる" do
    box = boxes(:pantry_food_box)
    assert_difference "Box.count", -1 do
      assert box.destroy
    end
  end

  # --- スコープ -------------------------------------------------------------

  test "expiring_within は指定日数以内（期限切れを含み期限なしを除く）を返す" do
    today = Date.new(2027, 1, 1)
    Stock.delete_all
    expired  = Stock.create!(item: items(:rice), quantity: 1, expires_on: today - 1)
    today_s  = Stock.create!(item: items(:rice), quantity: 1, expires_on: today)
    boundary = Stock.create!(item: items(:rice), quantity: 1, expires_on: today + 3)
    _later   = Stock.create!(item: items(:rice), quantity: 1, expires_on: today + 4)
    _no_exp  = Stock.create!(item: items(:rice), quantity: 1, expires_on: nil)

    assert_equal [expired, today_s, boundary].sort_by(&:id),
                 Stock.expiring_within(3, today: today).sort_by(&:id)
  end

  test "by_expiry は期限の近い順に並べ、期限なしは末尾" do
    Stock.delete_all
    no_exp = Stock.create!(item: items(:rice), quantity: 1, expires_on: nil)
    late   = Stock.create!(item: items(:rice), quantity: 1, expires_on: Date.new(2027, 5, 1))
    early  = Stock.create!(item: items(:rice), quantity: 1, expires_on: Date.new(2027, 1, 1))

    assert_equal [early, late, no_exp], Stock.by_expiry.to_a
  end
end
