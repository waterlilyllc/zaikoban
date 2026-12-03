require "test_helper"

# TICKET-010: 在庫を使う・補充する
class StockAdjustmentTest < ActiveSupport::TestCase
  def stock_with(quantity)
    Stock.create!(item: items(:milk), location: locations(:fridge), quantity:)
  end

  # --- 使う ---

  test "consume uses 1 by default" do
    stock = stock_with(3)

    result = StockAdjustment.consume(stock)

    assert_equal :consumed, result.status
    assert_predicate result, :success?
    assert_equal BigDecimal("1"), result.amount
    assert_equal BigDecimal("2"), stock.reload.quantity
    assert_equal BigDecimal("2"), result.stock.quantity
  end

  test "consume uses everything left when less than the step remains" do
    stock = stock_with(BigDecimal("0.25"))

    result = StockAdjustment.consume(stock)

    assert_equal :consumed, result.status
    assert_equal BigDecimal("0.25"), result.amount
    assert_equal 0, stock.reload.quantity
  end

  test "consume with exactly the remaining amount reaches zero" do
    stock = stock_with(1)

    assert_equal :consumed, StockAdjustment.consume(stock).status
    assert_equal 0, stock.reload.quantity
  end

  test "consume accepts a fractional amount" do
    stock = stock_with(BigDecimal("1.25"))

    result = StockAdjustment.consume(stock, amount: "0.25")

    assert_equal BigDecimal("0.25"), result.amount
    assert_equal BigDecimal("1"), stock.reload.quantity
  end

  test "consume caps a large amount at the remaining quantity" do
    stock = stock_with(2)

    result = StockAdjustment.consume(stock, amount: "5")

    assert_equal BigDecimal("2"), result.amount
    assert_equal 0, stock.reload.quantity
  end

  test "consume on an empty stock is reported and changes nothing" do
    stock = stock_with(0)

    result = StockAdjustment.consume(stock)

    assert_equal :empty, result.status
    assert_not_predicate result, :success?
    assert_nil result.amount
    assert_equal 0, stock.reload.quantity
  end

  test "consume reads the latest quantity under the lock (stale instances never go below zero)" do
    stock = stock_with(1)
    stale = Stock.find(stock.id)

    assert_equal :consumed, StockAdjustment.consume(stock).status
    result = StockAdjustment.consume(stale)

    assert_equal :empty, result.status
    assert_equal 0, stock.reload.quantity
  end

  test "stale instances do not lose updates" do
    stock = stock_with(5)
    a = Stock.find(stock.id)
    b = Stock.find(stock.id)

    StockAdjustment.consume(a)
    StockAdjustment.replenish(b, amount: "2")

    assert_equal BigDecimal("6"), stock.reload.quantity
  end

  # --- 量の検証 ---

  test "blank amounts mean the default step" do
    [nil, "", "  "].each do |amount|
      assert_equal BigDecimal("1"), StockAdjustment.parse_amount(amount), amount.inspect
    end
  end

  test "valid amounts are parsed, including full-width digits" do
    assert_equal BigDecimal("0.25"), StockAdjustment.parse_amount("0.25")
    assert_equal BigDecimal("2.5"), StockAdjustment.parse_amount("２．５")
    assert_equal BigDecimal("3"), StockAdjustment.parse_amount(3)
  end

  test "invalid amounts are rejected" do
    ["abc", "0", "-1", "0.001", "1e400", "NaN"].each do |amount|
      assert_nil StockAdjustment.parse_amount(amount), amount.inspect
    end
  end

  test "an invalid amount changes nothing" do
    stock = stock_with(3)

    %i[consume replenish].each do |op|
      result = StockAdjustment.public_send(op, stock, amount: "-1")
      assert_equal :invalid_amount, result.status, op
    end
    assert_equal BigDecimal("3"), stock.reload.quantity
  end

  # --- 補充 ---

  test "replenish adds 1 by default" do
    stock = stock_with(BigDecimal("0.25"))

    result = StockAdjustment.replenish(stock)

    assert_equal :replenished, result.status
    assert_predicate result, :success?
    assert_equal BigDecimal("1"), result.amount
    assert_equal BigDecimal("1.25"), stock.reload.quantity
  end

  test "replenish an empty stock" do
    stock = stock_with(0)

    StockAdjustment.replenish(stock, amount: "0.5")

    assert_equal BigDecimal("0.5"), stock.reload.quantity
  end

  test "replenish refuses to exceed the storable limit" do
    stock = stock_with(BigDecimal("99999999"))

    result = StockAdjustment.replenish(stock)

    assert_equal :too_large, result.status
    assert_equal BigDecimal("99999999"), stock.reload.quantity
    assert_equal :replenished, StockAdjustment.replenish(stock, amount: "0.99").status
  end
end
