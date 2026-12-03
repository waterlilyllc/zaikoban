require "test_helper"

# TICKET-014: ホーム以外の全画面の戻るリンク（行き先のラベル付き）
class BackLinksTest < ActionDispatch::IntegrationTest
  BASE = "http://www.example.com".freeze
  FOCUS_RING = "focus-visible:outline-primary".freeze

  def back_link
    css_select("[data-testid=back-link]").sole
  end

  def assert_back_link(path, label)
    link = back_link
    assert_equal path, link["href"]
    assert_equal label, link["aria-label"]
    assert_includes link["class"].split, FOCUS_RING
    assert_equal "true", link.css(".material-symbols-outlined").sole["aria-hidden"]
  end

  def get_with_referer(path, referer)
    get path, headers: { "HTTP_REFERER" => referer }
    assert_response :success
  end

  # --- 備蓄一覧・買い物リスト: ホームへ ---------------------------------------

  test "備蓄一覧と買い物リストはホームへ戻る（Referer に依らない）" do
    [stocks_path, shopping_list_items_path].each do |path|
      get_with_referer path, "#{BASE}/items/#{items(:milk).id}"
      assert_back_link root_path, "ホームへ戻る"
    end
  end

  # --- 品目詳細 ---------------------------------------------------------------

  test "品目詳細はホーム・備蓄一覧（条件付き）・買い物リストから開いたらそこへ戻る" do
    {
      "#{BASE}/" => ["/", "ホームへ戻る"],
      "#{BASE}/stocks?filter=restock&q=%E7%89%9B" => ["/stocks?filter=restock&q=%E7%89%9B", "備蓄一覧へ戻る"],
      "#{BASE}/shopping_list" => ["/shopping_list", "買い物リストへ戻る"]
    }.each do |referer, (path, label)|
      get_with_referer item_path(items(:milk)), referer
      assert_back_link path, label
    end
  end

  test "品目詳細はそれ以外（直接・追加フォーム・他のホスト・自画面）なら備蓄一覧へ戻る" do
    [nil, "#{BASE}/stocks/new", "https://evil.example/", "#{BASE}#{item_path(items(:milk))}"].each do |referer|
      get item_path(items(:milk)), headers: referer ? { "HTTP_REFERER" => referer } : {}
      assert_back_link stocks_path, "備蓄一覧へ戻る"
    end
  end

  test "品目詳細は妥当な return_to を優先する" do
    get item_path(items(:milk), return_to: "/shopping_list"), headers: { "HTTP_REFERER" => "#{BASE}/" }

    assert_back_link "/shopping_list", "買い物リストへ戻る"
  end

  # --- 追加フォーム -----------------------------------------------------------

  test "追加フォームはホーム・備蓄一覧・品目詳細から開いたらそこへ戻る" do
    get_with_referer new_stock_path, "#{BASE}/"
    assert_back_link "/", "ホームへ戻る"

    get_with_referer new_stock_path, "#{BASE}/stocks"
    assert_back_link "/stocks", "備蓄一覧へ戻る"

    get_with_referer new_stock_path, "#{BASE}#{item_path(items(:milk))}"
    assert_back_link item_path(items(:milk)), "品目の詳細へ戻る"
  end

  test "追加フォームはそれ以外なら備蓄一覧へ戻る" do
    get_with_referer new_stock_path, "#{BASE}/shopping_list"
    assert_back_link stocks_path, "備蓄一覧へ戻る"
  end

  test "入力不正で再表示した追加フォームは備蓄一覧へ戻る" do
    post stocks_path, params: { stock: { name: "" } }, headers: { "HTTP_REFERER" => "#{BASE}/stocks/new" }

    assert_response :unprocessable_entity
    assert_back_link stocks_path, "備蓄一覧へ戻る"
  end
end
