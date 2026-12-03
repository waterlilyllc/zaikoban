require "test_helper"

class HomeDashboardTest < ActiveSupport::TestCase
  # データソース契約を満たす最小のスタブ
  StubSource = Struct.new(:summary, :expiring_stocks, :restock_items, :unstored_stocks, keyword_init: true)

  def expiring(name, expires_on, days_left)
    HomeDashboard::ExpiringStock.new(id: name.hash, name:, quantity: 1, unit: "個", location_name: nil, expires_on:, days_left:)
  end

  setup do
    today = Date.new(2026, 12, 3)
    @summary = HomeDashboard::Summary.new(in_stock_count: 10, expiring_count: 7, restock_count: 5, unstored_count: 3)
    @restock = [HomeDashboard::RestockItem.new(id: 10, name: "米", quantity: 1, threshold: 2, unit: "袋")]
    @unstored = [HomeDashboard::UnstoredStock.new(id: 11, name: "洗剤", quantity: 2, unit: "本")]
    @source = StubSource.new(
      summary: @summary,
      expiring_stocks: [
        expiring("卵", today + 5, 5),
        expiring("豆腐", today + 1, 1),
        expiring("ヨーグルト", today + 1, 1),
        expiring("ハム", today - 1, -1)
      ],
      restock_items: @restock,
      unstored_stocks: @unstored
    )
    @dashboard = HomeDashboard.new(source: @source)
  end

  test "summary is passed through from the source (not derived from card counts)" do
    assert_same @summary, @dashboard.summary
  end

  test "expiring_stocks are ordered by expiry date then name" do
    assert_equal %w[ハム ヨーグルト 豆腐 卵], @dashboard.expiring_stocks.map(&:name)
  end

  test "restock_items and unstored_stocks come from the source" do
    assert_equal @restock, @dashboard.restock_items
    assert_equal @unstored, @dashboard.unstored_stocks
  end

  test "returned collections are frozen" do
    assert_predicate @dashboard.expiring_stocks, :frozen?
    assert_predicate @dashboard.restock_items, :frozen?
    assert_predicate @dashboard.unstored_stocks, :frozen?
  end

  test "works with the demo source" do
    dashboard = HomeDashboard.new(source: HomeDashboard::DemoSource.new(today: Date.new(2026, 12, 3)))
    assert_equal %w[牛乳 レトルトカレー], dashboard.expiring_stocks.map(&:name)
  end
end
