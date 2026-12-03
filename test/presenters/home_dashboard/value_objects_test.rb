require "test_helper"

class HomeDashboard::ValueObjectsTest < ActiveSupport::TestCase
  test "RestockItem labels current quantity and threshold with unit" do
    item = HomeDashboard::RestockItem.new(name: "トイレットペーパー", quantity: BigDecimal("2.0"), threshold: 6, unit: "ロール")

    assert_equal "2ロール", item.quantity_label
    assert_equal "6ロール", item.threshold_label
    assert_predicate item, :frozen?
  end

  test "UnstoredStock labels quantity with unit" do
    stock = HomeDashboard::UnstoredStock.new(name: "ティッシュペーパー", quantity: 5, unit: "箱")

    assert_equal "5箱", stock.quantity_label
    assert_predicate stock, :frozen?
  end

  test "UnstoredStock always labels its location as unset, same wording as ExpiringStock" do
    stock = HomeDashboard::UnstoredStock.new(name: "ティッシュペーパー", quantity: 5, unit: "箱")

    assert_equal "場所未設定", stock.location_label
    assert_equal HomeDashboard::UNSET_LOCATION_LABEL, stock.location_label
  end

  test "Summary holds the four counts" do
    summary = HomeDashboard::Summary.new(in_stock_count: 24, expiring_count: 2, restock_count: 2, unstored_count: 1)

    assert_equal [24, 2, 2, 1], summary.deconstruct
    assert_raises(ArgumentError) { HomeDashboard::Summary.new(in_stock_count: 1) }
  end
end
