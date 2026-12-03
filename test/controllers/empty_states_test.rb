require "test_helper"

# TICKET-018: 空状態（空の DB・条件に一致しない場合）
class EmptyStatesTest < ActionDispatch::IntegrationTest
  FOCUS_RING = "focus-visible:outline-primary".freeze

  # フィクスチャを消して空の DB にする（外部キーの順に削除）
  def empty_database!
    ShoppingListItem.delete_all
    Stock.delete_all
    Box.delete_all
    Location.delete_all
    Item.delete_all
  end

  def assert_action(scope, href, label)
    assert_select scope, "a[href=?]", href, text: /#{Regexp.escape(label)}/ do |links|
      assert_includes links.first["class"].split, "min-h-11"
      assert_includes links.first["class"].split, FOCUS_RING
    end
  end

  # --- 備蓄一覧 ---

  test "/stocks with no stocks guides to the add form" do
    empty_database!

    get stocks_path

    assert_response :success
    section = css_select("main[data-testid=stock-list] [data-testid=stock-list-empty]").sole
    assert_select section, "[data-testid=empty-state-title]", "まだ備蓄がありません"
    assert_select section, "[data-testid=empty-state-description]", text: /最初の備蓄を登録/
    assert_action section, "/stocks/new", "備蓄を追加する"
    assert_select "[data-testid=stock-list-no-results]", 0
  end

  test "/stocks search with no match offers clearing the search" do
    get stocks_path(q: "存在しない品")

    section = css_select("[data-testid=stock-list-no-results]").sole
    assert_select section, ".material-symbols-outlined", "search_off"
    assert_select section, "[data-testid=empty-state-title]", "「存在しない品」に一致する備蓄はありません"
    assert_select section, "[data-testid=empty-state-description]", "別のことばで探すか、検索をクリアしてください"
    assert_action section, "/stocks", "検索をクリア"
    assert_select "[data-testid=stock-list-empty]", 0
  end

  test "/stocks filter with no match offers clearing the filter" do
    get stocks_path(filter: "unstored")

    section = css_select("[data-testid=stock-list-no-results]").sole
    assert_select section, ".material-symbols-outlined", "filter_alt_off"
    assert_select section, "[data-testid=empty-state-title]", "「しまい待ち」に一致する備蓄はありません"
    assert_select section, "[data-testid=empty-state-description]", "ほかの在庫は絞り込みを解除すると表示されます"
    assert_action section, "/stocks", "絞り込みを解除"
  end

  test "/stocks search and filter with no match mention both and clear both" do
    get stocks_path(filter: "unstored", q: "牛乳")

    section = css_select("[data-testid=stock-list-no-results]").sole
    assert_select section, "[data-testid=empty-state-title]", "「牛乳」に一致する備蓄はありません"
    assert_select section, "[data-testid=empty-state-description]",
                  "「しまい待ち」で絞り込み中です。検索と絞り込みを解除すると、すべての備蓄を表示します"
    assert_action section, "/stocks", "検索と絞り込みを解除"
  end

  test "/stocks search on an empty database is a no-results state, not the no-stocks state" do
    empty_database!

    get stocks_path(q: "牛乳")

    assert_select "[data-testid=stock-list-no-results]", 1
    assert_select "[data-testid=stock-list-empty]", 0
  end

  # --- 買い物リスト ---

  test "/shopping_list with nothing at all explains how to add items" do
    empty_database!

    get shopping_list_items_path

    assert_response :success
    guide = css_select("[data-testid=shopping-list] [data-testid=shopping-list-guide]").sole
    assert_select guide, "[data-testid=empty-state-title]", "買い物リストは空です"
    assert_select guide, "[data-testid=empty-state-description]", text: /品目の詳細画面の「買い物に追加」/
    assert_select guide, "[data-testid=empty-state-description]", text: /ホームの「補充が必要なもの」/
    assert_action guide, "/stocks", "備蓄一覧を見る"
    # セクションの見出しと各空状態は残す
    assert_select "h1", 1
    assert_select "section[data-testid=shopping-list-section-unpurchased] h2", text: /未購入/
    assert_select "[data-testid=shopping-list-unpurchased-empty] [data-testid=empty-state-title]", "買うものはありません"
    assert_select "[data-testid=shopping-list-purchased-empty] [data-testid=empty-state-title]", "購入済みの項目はまだありません"
  end

  test "/shopping_list with only purchased items shows the unpurchased empty state without the guide" do
    ShoppingListItem.unpurchased.delete_all

    get shopping_list_items_path

    assert_select "[data-testid=shopping-list-guide]", 0
    assert_select "[data-testid=shopping-list-unpurchased-empty]", 1
    assert_select "[data-testid=shopping-list-purchased-empty]", 0
  end

  test "/shopping_list with only unpurchased items shows the purchased empty state without the guide" do
    ShoppingListItem.purchased.delete_all

    get shopping_list_items_path

    assert_select "[data-testid=shopping-list-guide]", 0
    assert_select "[data-testid=shopping-list-unpurchased-empty]", 0
    assert_select "[data-testid=shopping-list-purchased-empty]", 1
  end

  # --- アイテム詳細 ---

  test "/items/:id without stocks offers adding a stock with the name prefilled" do
    item = items(:rice)

    get item_path(item)

    empty = css_select("section[data-testid=item-breakdown] [data-testid=item-breakdown-empty]").sole
    assert_select empty, "[data-testid=empty-state-title]", "在庫はありません"
    assert_select empty, "[data-testid=empty-state-description]", "買ってきたら在庫を登録しましょう"
    assert_action empty, new_stock_path(name: "お米"), "在庫を追加する"
  end

  test "/stocks/new prefills the name from the query parameter" do
    get new_stock_path(name: "お米")

    assert_response :success
    assert_select "input#stock_name[value=?]", "お米"
  end

  test "/stocks/new escapes the prefilled name and ignores other parameters" do
    get new_stock_path(name: %("><script>x</script>), quantity: "5")

    assert_not_includes response.body, "<script>x</script>"
    assert_select "input#stock_quantity:not([value])"
  end

  test "/stocks/new without a name keeps the field empty" do
    get new_stock_path

    assert_select "input#stock_name:not([value])"
  end

  # --- ホーム ---

  test "home on an empty database shows the first-run guide and per-section messages" do
    empty_database!

    get root_path

    assert_response :success
    guide = css_select("[data-testid=home-root] [data-testid=home-first-run]").sole
    assert_select guide, "[data-testid=empty-state-title]", "最初の備蓄を登録しましょう"
    assert_select guide, "[data-testid=empty-state-description]", text: /期限が近いもの/
    assert_action guide, "/stocks/new", "備蓄を追加する"
    {
      "home-expiring" => "期限が近いものはありません",
      "home-restock" => "補充が必要なものはありません",
      "home-unstored" => "しまい待ちはありません"
    }.each do |testid, message|
      assert_select "section[data-testid=?]", testid do
        assert_select "h2", 1
        assert_select "a", text: "すべて見る"
        assert_select "[data-testid=section-empty] [data-testid=empty-state-title]", message
        assert_select "[data-testid=section-empty] .material-symbols-outlined[aria-hidden=true]", 1
      end
    end
  end

  test "home is not first-run once something is in stock, even if every section is empty" do
    empty_database!
    location = Location.create!(name: "棚")
    Stock.create!(item: Item.create!(name: "米"), location:, quantity: 5, expires_on: Date.current + 365)

    get root_path

    assert_select "[data-testid=home-first-run]", 0
    assert_select "[data-testid=section-empty]", 3
  end

  test "home with fixtures shows no first-run guide" do
    get root_path

    assert_select "[data-testid=home-first-run]", 0
  end

  # --- 空の DB で全画面が表示できる ---

  test "every top-level screen responds 200 on an empty database" do
    empty_database!

    [root_path, stocks_path, stocks_path(q: "x"), stocks_path(filter: "expiring"), shopping_list_items_path, new_stock_path].each do |path|
      get path
      assert_response :success, path
    end
  end
end
