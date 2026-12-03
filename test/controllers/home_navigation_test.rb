require "test_helper"
require "minitest/mock"

# TICKET-004: ホーム導線の仮接続
class HomeNavigationTest < ActionDispatch::IntegrationTest
  FOCUS_RING = "focus-visible:outline-primary".freeze

  def home_links
    css_select("[data-testid=home-root] a[href]")
  end

  test "header has a labelled search link with the search hint" do
    get "/"

    assert_select "[data-testid=home-header] a[href=?][aria-label=?]", "/stocks?focus=search", "備蓄を検索" do
      assert_select ".material-symbols-outlined", "search"
    end
  end

  test "each section has a labelled see-all link with its filter hint" do
    get "/"

    {
      "home-expiring" => ["/stocks?filter=expiring", "期限が近いものをすべて見る"],
      "home-restock" => ["/stocks?filter=restock", "補充が必要なものをすべて見る"],
      "home-unstored" => ["/stocks?filter=unstored", "しまい待ちをすべて見る"]
    }.each do |testid, (href, label)|
      assert_select "section[data-testid=?] a[href=?][aria-label=?]", testid, href, label, text: "すべて見る"
    end
  end

  test "see-all links remain when sections are empty" do
    empty_source = Struct.new(:summary, :expiring_stocks, :restock_items, :unstored_stocks).new(
      HomeDashboard::Summary.new(in_stock_count: 0, expiring_count: 0, restock_count: 0, unstored_count: 0), [], [], []
    )

    HomeDashboard::DatabaseSource.stub(:new, empty_source) { get "/" }

    assert_select "section[data-testid=home-expiring] a[href=?]", "/stocks?filter=expiring"
    assert_select "section[data-testid=home-restock] a[href=?]", "/stocks?filter=restock"
    assert_select "section[data-testid=home-unstored] a[href=?]", "/stocks?filter=unstored"
  end

  test "summary has a link to the full stock list" do
    get "/"

    assert_select "[data-testid=home-summary] a[href=?]", "/stocks", text: /在庫リストへ/
  end

  test "bottom nav links 備蓄 to the stock list and keeps home as current" do
    get "/"

    assert_select "[data-testid=home-bottom-nav] a[href=?]", "/stocks", text: /備蓄/
    assert_select "[data-testid=home-bottom-nav] [aria-current=page]", text: /ホーム/
  end

  test "cards without a saved item id link to the stock list (TICKET-008)" do
    source = Struct.new(:summary, :expiring_stocks, :restock_items, :unstored_stocks).new(
      HomeDashboard::Summary.new(in_stock_count: 0, expiring_count: 0, restock_count: 1, unstored_count: 1), [],
      [HomeDashboard::RestockItem.new(id: nil, name: "水", quantity: 1, threshold: 6, unit: "本")],
      [HomeDashboard::UnstoredStock.new(id: nil, name: "紙", quantity: 1, unit: "箱")]
    )

    HomeDashboard::DatabaseSource.stub(:new, source) { get "/" }

    %w[restock-card unstored-card].each do |testid|
      assert_equal ["/stocks"], css_select("a:has(> [data-testid=#{testid}])").map { |a| a["href"] }, testid
    end
  end

  test "cards whose source carries a saved item id link to the item detail" do
    source = Struct.new(:summary, :expiring_stocks, :restock_items, :unstored_stocks).new(
      HomeDashboard::Summary.new(in_stock_count: 1, expiring_count: 1, restock_count: 1, unstored_count: 1),
      [HomeDashboard::ExpiringStock.new(id: 11, name: "牛乳", quantity: 1, unit: "本", location_name: "冷蔵庫",
                                        expires_on: Date.current + 2, days_left: 2)],
      [HomeDashboard::RestockItem.new(id: 12, name: "水", quantity: 1, threshold: 6, unit: "本")],
      [HomeDashboard::UnstoredStock.new(id: 13, name: "紙", quantity: 1, unit: "箱")]
    )

    HomeDashboard::DatabaseSource.stub(:new, source) { get "/" }

    { "expiring-card" => "/items/11", "restock-card" => "/items/12", "unstored-card" => "/items/13" }.each do |testid, href|
      assert_equal [href], css_select("a:has(> [data-testid=#{testid}])").map { |a| a["href"] }, testid
    end
  end

  test "FAB links to the add form with an accessible name" do
    get "/"

    assert_select "[data-testid=home-root] a[data-testid=home-fab][href=?][aria-label=?]", "/stocks/new", "備蓄を追加" do
      assert_select ".material-symbols-outlined", "add"
    end
  end

  test "every home link resolves to a 200 page" do
    get "/"
    hrefs = home_links.map { |a| a["href"] }.uniq

    # デモのカードは /stocks に集約される（TICKET-008）ため、異なるリンク先は 6 つ以上
    assert_operator hrefs.size, :>=, 6
    hrefs.each do |href|
      get href
      assert_response :success, "#{href} should respond 200"
    end
  end

  test "every home link has a visible keyboard focus ring" do
    get "/"

    home_links.each do |a|
      assert_includes a["class"].to_s.split, FOCUS_RING, "#{a['href']} needs focus_ring_class"
    end
  end

  test "links do not nest interactive elements" do
    get "/"

    assert_select "[data-testid=home-root] a a", 0
    assert_select "[data-testid=home-root] a button", 0
  end
end
