require "test_helper"
require "minitest/mock"

# TICKET-017: ホームの補充カードからの「買い物に追加」
class HomeShoppingTest < ActionDispatch::IntegrationTest
  FOCUS_RING = "focus-visible:outline-primary".freeze

  Source = Struct.new(:summary, :expiring_stocks, :restock_items, :unstored_stocks)

  def get_home_with(restock_items)
    source = Source.new(
      HomeDashboard::Summary.new(in_stock_count: 0, expiring_count: 0, restock_count: restock_items.size, unstored_count: 0),
      [], restock_items, []
    )
    HomeDashboard::DatabaseSource.stub(:new, source) { get "/" }
    assert_response :success
  end

  def restock(id:, name:, in_shopping_list: false)
    HomeDashboard::RestockItem.new(id:, name:, quantity: 1, threshold: 6, unit: "本", in_shopping_list:)
  end

  def restock_li(name)
    css_select("[data-testid=home-restock] li").find { |li| li.text.include?(name) }
  end

  test "保存済みの品目を指す補充カードには、カードのリンクの外に「買い物に追加」のボタンを置く" do
    get_home_with([restock(id: 12, name: "水")])

    li = restock_li("水")
    form = li.css("form").sole
    assert_equal shopping_list_items_path, form["action"]
    assert_equal "post", form["method"]
    assert_equal "12", form.css("input[type=hidden][name=item_id]").sole["value"]

    button = form.css("button[type=submit][data-testid=restock-add-to-shopping]").sole
    assert_equal "水を買い物に追加", button.text.gsub(/\s+/, "").delete_prefix("add_shopping_cart")
    assert_empty li.css("a button, a form"), "操作要素が入れ子になっている"
  end

  test "買い物リストに入っている補充カードは「追加済み」を買い物リストへのリンクで示す" do
    get_home_with([restock(id: 12, name: "水", in_shopping_list: true)])

    li = restock_li("水")
    assert_empty li.css("form")
    link = li.css("a[data-testid=restock-in-shopping-list]").sole
    assert_equal shopping_list_items_path, link["href"]
    assert_equal "水は買い物リストに追加済み", link.text.gsub(/\s+/, "").delete_prefix("shopping_cart_checkout")
    assert_equal "true", link.css(".material-symbols-outlined").sole["aria-hidden"]
  end

  test "保存済みの品目を指さない（id なし）補充カードには追加の操作を出さない" do
    get_home_with([restock(id: nil, name: "水"), restock(id: nil, name: "紙")])

    assert_select "[data-testid=home-restock] [data-testid=restock-card]", 2
    assert_select "[data-testid=home-restock] form", 0
    assert_select "[data-testid=restock-add-to-shopping], [data-testid=restock-in-shopping-list]", 0
  end

  test "補充カード以外のセクションには追加の操作を出さない" do
    get_home_with([restock(id: 12, name: "水")])

    assert_select "[data-testid=home-expiring] form, [data-testid=home-unstored] form", 0
  end

  test "追加の操作は 44px 以上のタップ領域とフォーカスリングを持つ" do
    get_home_with([restock(id: 12, name: "水"), restock(id: 13, name: "紙", in_shopping_list: true)])

    controls = css_select("[data-testid=restock-add-to-shopping], [data-testid=restock-in-shopping-list]")
    assert_equal 2, controls.size
    controls.each do |control|
      classes = control["class"].split
      assert_includes classes, "min-h-11"
      assert_includes classes, FOCUS_RING
    end
  end
end
