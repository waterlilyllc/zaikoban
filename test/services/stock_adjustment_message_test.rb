require "test_helper"

# TICKET-010: 使う・補充の結果の通知文
class StockAdjustmentMessageTest < ActiveSupport::TestCase
  def result(status, stock, amount = nil)
    StockAdjustment::Result.new(status:, stock:, amount:)
  end

  def stock_with(quantity, item: items(:milk))
    Stock.create!(item:, location: locations(:fridge), quantity:)
  end

  test "consumed shows the used amount and the remaining quantity with unit" do
    stock = stock_with(BigDecimal("0.25"))
    Stock.create!(item: items(:milk), quantity: 5) # 要補充にならないように

    assert_equal({ notice: "牛乳を1本使いました（残り 1/4本）" }, StockAdjustmentMessage.for(result(:consumed, stock, BigDecimal("1"))))
  end

  test "consumed suggests the shopping list when the item becomes low on stock" do
    stock = stock_with(0, item: items(:water)) # 保存水: 目安 6、フィクスチャの 12 本は別の在庫
    stocks(:water_disaster_box).update!(quantity: 1)

    message = StockAdjustmentMessage.for(result(:consumed, stock, BigDecimal("1")))[:notice]

    assert_equal "保存水 2Lを1本使いました（残り 0本）。在庫が少なくなりました。買い物リストに追加できます", message
  end

  test "replenished shows the added amount and the remaining quantity" do
    stock = stock_with(BigDecimal("2.5"))

    assert_equal({ notice: "牛乳を1/2本補充しました（残り 2 1/2本）" }, StockAdjustmentMessage.for(result(:replenished, stock, BigDecimal("0.5"))))
  end

  test "unit-less items show plain numbers" do
    stock = stock_with(2, item: Item.create!(name: "単位なし"))

    assert_equal({ notice: "単位なしを1補充しました（残り 2）" }, StockAdjustmentMessage.for(result(:replenished, stock, BigDecimal("1"))))
  end

  test "failures are alerts" do
    stock = stock_with(0)

    assert_equal({ alert: "牛乳はもう残っていません" }, StockAdjustmentMessage.for(result(:empty, stock)))
    assert_equal({ alert: "量は0より大きい数（小数第2位まで）で指定してください" }, StockAdjustmentMessage.for(result(:invalid_amount, stock)))
    assert_equal({ alert: "牛乳をこれ以上補充できません（量が大きすぎます）" }, StockAdjustmentMessage.for(result(:too_large, stock)))
  end
end
