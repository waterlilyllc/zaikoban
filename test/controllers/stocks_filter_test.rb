require "test_helper"

# TICKET-019: /stocks?filter=expiring|restock|unstored（home-navigation の Query Parameter Contract）
class StocksFilterTest < ActionDispatch::IntegrationTest
  fixtures :all

  def card_names
    css_select("main[data-testid=stock-list] article[data-testid=stock-card] h2").map { |h| h.text.strip }
  end

  def count_queries(&block)
    queries = []
    callback = ->(*, payload) { queries << payload[:sql] unless payload[:name] == "SCHEMA" || payload[:cached] }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record", &block)
    queries
  end

  def add_stock(name, quantity: 1, threshold: nil, expires_on: nil, location: locations(:pantry))
    Stock.create!(item: Item.create!(name:, low_stock_threshold: threshold), quantity:, expires_on:, location:)
  end

  # --- 6.1 絞り込み ---

  test "filter=expiring lists stocks expiring within the warning window, including expired" do
    add_stock("期限切れパン", expires_on: Date.current - 1)
    add_stock("来月の缶詰", expires_on: Date.current + 30)

    get stocks_path(filter: "expiring")
    assert_response :success
    assert_equal %w[期限切れパン 牛乳 牛乳], card_names
  end

  test "filter=restock lists stocks of items that need restocking" do
    add_stock("切れた電池", quantity: 0)
    add_stock("少ない洗剤", quantity: 1, threshold: 2)
    add_stock("十分な米", quantity: 5, threshold: 2)

    get stocks_path(filter: "restock")
    assert_equal %w[切れた電池 少ない洗剤].sort, card_names.sort
    assert_select "[data-testid=stock-card-level][data-tone=out]", text: /在庫なし/
    assert_select "[data-testid=stock-card-level][data-tone=low]", text: /残りわずか/
  end

  test "filter=unstored lists stocks without location and box" do
    add_stock("しまってない水", location: nil)

    get stocks_path(filter: "unstored")
    assert_equal %w[しまってない水], card_names
    assert_select "article span", text: "場所未設定"
  end

  test "unknown filter values are ignored" do
    ["unknown", "", "EXPIRING"].each do |value|
      get stocks_path(filter: value)
      assert_response :success
      assert_equal 4, card_names.size
      assert_select "[data-testid=stock-filter-status]", 0
    end
    get stocks_path, params: { filter: ["expiring"] }
    assert_response :success
    assert_equal 4, card_names.size
  end

  test "filter combines with q" do
    add_stock("牛乳パン", expires_on: Date.current + 30)
    add_stock("パン", expires_on: Date.current)

    get stocks_path(filter: "expiring", q: "牛乳")
    assert_equal %w[牛乳 牛乳], card_names
  end

  test "level badge is judged by the item's total across all of its stocks" do
    item = Item.create!(name: "分けた水", low_stock_threshold: 2)
    Stock.create!(item:, quantity: 1, location: locations(:pantry))
    Stock.create!(item:, quantity: 2, location: locations(:closet))

    get stocks_path(q: "分けた水")
    assert_equal 2, card_names.size
    assert_select "[data-testid=stock-card-level]", 0

    get stocks_path(filter: "restock", q: "分けた水")
    assert_equal 0, card_names.size
  end

  test "filtering and level badges do not introduce N+1 queries" do
    add_stock("補充品0", quantity: 0)
    baseline = count_queries { get stocks_path(filter: "restock") }.size
    (1..4).each { |i| add_stock("補充品#{i}", quantity: 0) }
    assert_equal baseline, count_queries { get stocks_path(filter: "restock") }.size
    assert_equal 5, card_names.size
    assert_select "[data-testid=stock-card-level]", 5
  end

  test "list without filter does not grow queries with item count" do
    baseline = count_queries { get stocks_path }.size
    (1..4).each { |i| add_stock("追加#{i}", quantity: i) }
    assert_equal baseline, count_queries { get stocks_path }.size
  end

  # --- 6.2 絞り込み UI ---

  test "active filter shows a status chip with label, count and a clear link" do
    get stocks_path(filter: "expiring")

    assert_select "[data-testid=stock-filter-status][role=status]", 1 do
      assert_select "*", text: /期限が近いもの/
      assert_select "*", text: /2件/
      assert_select "a[data-testid=stock-filter-clear][href=?][aria-label=?]", "/stocks", "絞り込みを解除"
      assert_select "span.material-symbols-outlined[aria-hidden=true]", "filter_alt"
    end
  end

  test "filter clear link keeps the search query" do
    get stocks_path(filter: "expiring", q: "牛乳")
    assert_select "a[data-testid=stock-filter-clear][href=?]", stocks_path(q: "牛乳")
  end

  test "search form keeps the active filter as a hidden field" do
    get stocks_path(filter: "restock")
    assert_select "form[data-testid=stock-list-search] input[type=hidden][name=filter][value=restock]", 1
  end

  test "search form has no hidden filter without an active filter" do
    get stocks_path(filter: "bogus")
    assert_select "form[data-testid=stock-list-search] input[name=filter]", 0
  end

  test "search clear link keeps the active filter" do
    get stocks_path(filter: "expiring", q: "牛乳")
    assert_select "a[data-testid=stock-search-clear][href=?]", stocks_path(filter: "expiring")
  end

  test "zero results under a filter show the no-results state with the filter label" do
    get stocks_path(filter: "unstored")

    assert_equal 0, card_names.size
    assert_select "[data-testid=stock-list-empty]", 0
    assert_select "[data-testid=stock-list-no-results]", 1 do
      assert_select "p", text: "「しまい待ち」に一致する備蓄はありません"
      assert_select "a[href=?]", "/stocks", text: "絞り込みを解除"
    end
  end

  test "zero results with both q and filter mention the query and clear both" do
    get stocks_path(filter: "unstored", q: "牛乳")
    assert_select "[data-testid=stock-list-no-results]", 1 do
      assert_select "p", text: "「牛乳」に一致する備蓄はありません"
      assert_select "a[href=?]", "/stocks"
    end
  end

  test "home see-all links resolve to filtered lists" do
    get root_path
    %w[expiring restock unstored].each do |key|
      assert_select "a[href=?]", stocks_path(filter: key)
      get stocks_path(filter: key)
      assert_response :success
      assert_select "[data-testid=stock-filter-status]", text: /#{StockFilter::LABELS[key]}/
      get root_path
    end
  end
end
