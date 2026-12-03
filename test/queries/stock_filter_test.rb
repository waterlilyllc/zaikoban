require "test_helper"

class StockFilterTest < ActiveSupport::TestCase
  fixtures :all

  TODAY = Date.new(2026, 12, 3)

  # --- 3.1 正規化 ---

  %w[expiring restock unstored].each do |key|
    test "#{key} is a known filter" do
      filter = StockFilter.new(key, today: TODAY)
      assert_predicate filter, :active?
      assert_equal key, filter.key
      assert_equal StockFilter::LABELS.fetch(key), filter.label
    end
  end

  test "labels match the home section titles" do
    assert_equal({ "expiring" => "期限が近いもの", "restock" => "補充が必要なもの", "unstored" => "しまい待ち" }, StockFilter::LABELS)
  end

  [nil, "", "unknown", "EXPIRING", ["expiring"], { "a" => "restock" }].each do |raw|
    test "#{raw.inspect} is not an active filter" do
      filter = StockFilter.new(raw, today: TODAY)
      assert_not filter.active?
      assert_nil filter.key
      assert_nil filter.label
      relation = Stock.by_expiry
      assert_same relation, filter.call(relation)
    end
  end

  # --- 3.2 条件 ---

  def make_stock(name, quantity: 1, expires_on: nil, threshold: nil, location: locations(:fridge), box: nil, item: nil)
    item ||= Item.create!(name:, low_stock_threshold: threshold)
    Stock.create!(item:, quantity:, expires_on:, location:, box:)
  end

  test "expiring returns expired and within WARNING_DAYS, excluding later and no-expiry" do
    Stock.delete_all
    expired = make_stock("期限切れ品", expires_on: TODAY - 1)
    today = make_stock("今日品", expires_on: TODAY)
    edge = make_stock("7日品", expires_on: TODAY + ExpiryLabel::WARNING_DAYS)
    make_stock("8日品", expires_on: TODAY + ExpiryLabel::WARNING_DAYS + 1)
    make_stock("期限なし品")

    result = StockFilter.new("expiring", today: TODAY).call(Stock.by_expiry)
    assert_equal [expired, today, edge], result.to_a
  end

  test "restock returns stocks of items whose total is zero or at or below the threshold" do
    Stock.delete_all
    zero = make_stock("ゼロ品", quantity: 0)
    low = make_stock("少ない品", quantity: 2, threshold: 2)
    make_stock("十分品", quantity: 3, threshold: 2)
    make_stock("目安なし品", quantity: 1)

    split_item = Item.create!(name: "分散品", low_stock_threshold: 2)
    split_a = make_stock(nil, quantity: 1, item: split_item)
    split_b = make_stock(nil, quantity: 1, item: split_item) # 合計 2 <= 2

    plenty_item = Item.create!(name: "合計十分品", low_stock_threshold: 2)
    make_stock(nil, quantity: 1, item: plenty_item)
    make_stock(nil, quantity: 2, item: plenty_item) # 合計 3 > 2

    result = StockFilter.new("restock", today: TODAY).call(Stock.order(:id))
    assert_equal [zero, low, split_a, split_b], result.to_a
    assert result.to_a.all? { |s| s.item.low_stock? }
  end

  test "unstored returns stocks without location and box" do
    Stock.delete_all
    bare = make_stock("未収納品", location: nil)
    make_stock("場所あり品")
    make_stock("箱あり品", location: locations(:closet), box: boxes(:closet_disaster_box))

    assert_equal [bare], StockFilter.new("unstored", today: TODAY).call(Stock.all).to_a
  end

  test "keeps order and includes of the given relation" do
    relation = Stock.includes(:item, :location, box: :location).by_expiry
    result = StockFilter.new("expiring", today: Date.current).call(relation).to_a
    assert_equal [stocks(:milk_fridge_opened), stocks(:milk_fridge_new)], result
    assert result.all? { |s| s.association(:item).loaded? && s.association(:location).loaded? }
  end

  test "combines with StockSearch" do
    make_stock("パン", expires_on: Date.current)
    relation = StockSearch.new("牛乳").call(Stock.by_expiry)
    result = StockFilter.new("expiring", today: Date.current).call(relation)
    assert_equal %w[牛乳 牛乳], result.map { |s| s.item.name }
  end

  test "filtering runs as a single query" do
    queries = []
    callback = ->(*, payload) { queries << payload[:sql] unless payload[:name] == "SCHEMA" || payload[:cached] }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
      StockFilter.new("restock", today: TODAY).call(Stock.all).to_a
    end
    assert_equal 1, queries.size
  end
end
