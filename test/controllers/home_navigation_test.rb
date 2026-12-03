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

    HomeDashboard::DemoSource.stub(:new, empty_source) { get "/" }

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

  test "every card is wrapped in a link to its detail page" do
    get "/"

    {
      "expiring-card" => { "牛乳" => 1, "レトルトカレー" => 2 },
      "restock-card" => { "トイレットペーパー" => 3, "ミネラルウォーター 2L" => 4 },
      "unstored-card" => { "ティッシュペーパー" => 5 }
    }.each do |testid, cards|
      links = css_select("a:has(> [data-testid=#{testid}])")
      assert_equal cards.values.map { |id| "/stocks/#{id}" }, links.map { |a| a["href"] }, testid
      links.zip(cards.keys).each { |a, name| assert_includes a.text, name }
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

    assert_operator hrefs.size, :>=, 11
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
