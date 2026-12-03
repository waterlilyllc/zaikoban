require "test_helper"

class HomeDashboard::DemoSourceTest < ActiveSupport::TestCase
  TODAY = Date.new(2026, 12, 3)

  setup do
    @source = HomeDashboard::DemoSource.new(today: TODAY)
  end

  test "provides 2 expiring stocks, 2 restock items and 1 unstored stock" do
    assert_equal 2, @source.expiring_stocks.size
    assert_equal 2, @source.restock_items.size
    assert_equal 1, @source.unstored_stocks.size
  end

  test "every card has a unique fixed id for the detail link (TICKET-004)" do
    ids = (@source.expiring_stocks + @source.restock_items + @source.unstored_stocks).map(&:id)

    assert_equal [1, 2, 3, 4, 5], ids
    assert_equal ids, HomeDashboard::DemoSource.new(today: TODAY + 30).then { |s|
      (s.expiring_stocks + s.restock_items + s.unstored_stocks).map(&:id)
    }
  end

  test "returns value objects with name, quantity and unit" do
    records = @source.expiring_stocks + @source.restock_items + @source.unstored_stocks

    assert_equal [HomeDashboard::ExpiringStock, HomeDashboard::RestockItem, HomeDashboard::UnstoredStock].to_set,
                 records.map(&:class).to_set
    records.each do |record|
      assert record.name.present?
      assert_kind_of Numeric, record.quantity
      assert record.unit.present?
    end
  end

  test "expiring dates are relative to the given today" do
    milk = @source.expiring_stocks.find { |s| s.name == "牛乳" }

    assert_equal 2, milk.days_left
    assert_equal TODAY + 2, milk.expires_on
    assert_equal "冷蔵庫", milk.location_name

    later = HomeDashboard::DemoSource.new(today: TODAY + 100).expiring_stocks.find { |s| s.name == "牛乳" }
    assert_equal 2, later.days_left
    assert_equal TODAY + 102, later.expires_on
  end

  test "defaults today to Date.current" do
    travel_to Time.zone.local(2027, 1, 10, 12) do
      milk = HomeDashboard::DemoSource.new.expiring_stocks.find { |s| s.name == "牛乳" }
      assert_equal Date.new(2027, 1, 12), milk.expires_on
    end
  end

  test "summary counts match the cards and include the in-stock total" do
    summary = @source.summary

    assert_equal HomeDashboard::Summary.new(in_stock_count: 24, expiring_count: 2, restock_count: 2, unstored_count: 1), summary
  end

  test "restock and unstored demo contents" do
    assert_equal [["トイレットペーパー", "2ロール", "6ロール"], ["ミネラルウォーター 2L", "1本", "6本"]],
                 @source.restock_items.map { |i| [i.name, i.quantity_label, i.threshold_label] }
    assert_equal [["ティッシュペーパー", "5箱"]], @source.unstored_stocks.map { |s| [s.name, s.quantity_label] }
  end

  test "does not query the database" do
    queries = []
    callback = ->(*, payload) { queries << payload[:sql] unless %w[SCHEMA TRANSACTION].include?(payload[:name]) }

    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
      source = HomeDashboard::DemoSource.new
      source.summary
      source.expiring_stocks
      source.restock_items
      source.unstored_stocks
    end

    assert_empty queries
  end
end
