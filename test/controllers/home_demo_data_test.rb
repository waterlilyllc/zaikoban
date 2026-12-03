require "test_helper"
require "minitest/mock"

# TICKET-003: ホームの仮データ表示
class HomeDemoDataTest < ActionDispatch::IntegrationTest
  test "summary shows the four demo counts with labels" do
    get "/"

    {
      "summary-in-stock" => ["在庫あり", "24"],
      "summary-expiring" => ["期限間近", "2"],
      "summary-restock" => ["要補充", "2"],
      "summary-unstored" => ["しまい待ち", "1"]
    }.each do |testid, (label, count)|
      assert_select "[data-testid=home-summary] [data-testid=?]", testid do
        assert_select "dt", label
        assert_select "dd", count
      end
    end
    assert_select "[data-testid=home-summary]", text: /—/, count: 0
  end

  test "expiring section lists 2 cards ordered by expiry with labels" do
    get "/"

    assert_select "section[data-testid=home-expiring]" do
      assert_select "h2", "期限が近いもの"
      assert_select "ul > li [data-testid=expiring-card]", 2
      assert_select "[data-testid=expiring-card] h3" do |names|
        assert_equal %w[牛乳 レトルトカレー], names.map { |n| n.text.strip }
      end
    end
    assert_select "[data-testid=expiring-card]", text: /冷蔵庫/
    assert_select "[data-testid=expiring-card]", text: /1本/
  end

  test "expiring badges use the shared 3-tier expiry status (TICKET-019)" do
    get "/"

    assert_select "[data-testid=expiring-badge][data-kind=expiry][data-tone=danger].bg-error-container.text-on-error-container", text: /残り2日/
    assert_select "[data-testid=expiring-badge][data-kind=expiry][data-tone=normal].bg-surface-container-high.text-on-surface-variant", text: /残り12日/
    assert_select "[data-testid=expiring-badge].bg-tertiary-fixed", 0
  end

  test "restock cards show the shared stock level badge (TICKET-019)" do
    get "/"

    assert_select "[data-testid=restock-card] [data-testid=restock-badge][data-kind=level][data-tone=low]", 2
    assert_select "[data-testid=restock-badge]", text: /残りわずか/
  end

  test "restock section lists 2 cards with current and target quantities" do
    get "/"

    assert_select "section[data-testid=home-restock]" do
      assert_select "h2", "補充が必要なもの"
      assert_select "ul > li [data-testid=restock-card]", 2
    end
    assert_select "[data-testid=restock-card]", text: /トイレットペーパー.*残り\s*2ロール.*目安\s*6ロール/m
    assert_select "[data-testid=restock-card]", text: /ミネラルウォーター 2L.*残り\s*1本.*目安\s*6本/m
  end

  test "unstored section lists 1 card with unset location" do
    get "/"

    assert_select "section[data-testid=home-unstored]" do
      assert_select "h2", "しまい待ち"
      assert_select "ul > li [data-testid=unstored-card]", 1
    end
    assert_select "[data-testid=unstored-card]", text: /ティッシュペーパー.*5箱.*場所未設定/m
  end

  test "card icons are rendered via icon helper" do
    get "/"

    %w[expiring-card restock-card unstored-card].each do |testid|
      assert_select "[data-testid=?] .material-symbols-outlined[aria-hidden=true]", testid
    end
  end

  test "empty sections show a simple message instead of failing" do
    empty_source = Struct.new(:summary, :expiring_stocks, :restock_items, :unstored_stocks).new(
      HomeDashboard::Summary.new(in_stock_count: 0, expiring_count: 0, restock_count: 0, unstored_count: 0), [], [], []
    )

    HomeDashboard::DemoSource.stub(:new, empty_source) { get "/" }

    assert_response :success
    %w[home-expiring home-restock home-unstored].each do |testid|
      assert_select "section[data-testid=?]", testid do
        assert_select "h2"
        assert_select "ul", 0
        assert_select "[data-testid=section-empty]", "該当するものはありません"
      end
    end
  end

  test "item names are HTML-escaped" do
    name = %(<script>alert("x")</script>)
    source = Struct.new(:summary, :expiring_stocks, :restock_items, :unstored_stocks).new(
      HomeDashboard::Summary.new(in_stock_count: 1, expiring_count: 0, restock_count: 0, unstored_count: 1), [], [],
      [HomeDashboard::UnstoredStock.new(id: 1, name:, quantity: 1, unit: "個")]
    )

    HomeDashboard::DemoSource.stub(:new, source) { get "/" }

    assert_not_includes response.body, name
    assert_select "[data-testid=unstored-card] h3", name
  end

  test "GET / issues no database queries" do
    queries = []
    callback = ->(*, payload) { queries << payload[:sql] unless %w[SCHEMA TRANSACTION].include?(payload[:name]) }

    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { get "/" }

    assert_response :success
    assert_empty queries
  end
end
