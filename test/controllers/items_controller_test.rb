require "test_helper"

# TICKET-008: アイテム詳細画面 /items/:id
class ItemsControllerTest < ActionDispatch::IntegrationTest
  fixtures :all

  FOCUS_RING = "focus-visible:outline-primary".freeze

  def count_queries(&)
    queries = []
    callback = ->(*, payload) { queries << payload[:sql] unless %w[SCHEMA TRANSACTION].include?(payload[:name]) }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record", &)
    queries
  end

  # --- 2.1 ルーティング ---

  test "only show is routed for items" do
    actions = Rails.application.routes.routes
      .select { |r| r.defaults[:controller] == "items" }
      .map { |r| r.defaults[:action] }
    assert_equal %w[show], actions.uniq
    assert_routing "/items/1", controller: "items", action: "show", id: "1"
    assert_equal "/items/3", item_path(3)
  end

  # --- 2.2 200 / 404 / クエリ数 ---

  test "GET /items/:id responds 200 with the item title" do
    get item_path(items(:milk))

    assert_response :success
    assert_equal "text/html", response.media_type
    assert_select "title", "牛乳 - 在庫番"
  end

  test "missing item responds 404" do
    get "/items/0"
    assert_response :not_found
  end

  test "non-numeric id responds 404" do
    get "/items/abc"
    assert_response :not_found
  end

  test "query count does not grow with the number of stocks" do
    # 保存水は場所・箱付きの在庫を持つため、基準の時点で全ての事前読み込みクエリが出る
    item = items(:water)
    get item_path(item) # 初回のスキーマ読み込み等を除外する
    before = count_queries { get item_path(item) }.size

    3.times do |i|
      Stock.create!(item:, location: locations(:pantry), box: boxes(:pantry_food_box), quantity: 1, expires_on: Date.current + 10 + i)
      Stock.create!(item:, location: locations(:closet), quantity: 1)
    end
    after = count_queries { get item_path(item) }.size

    assert_response :success
    assert_equal before, after
    assert_operator after, :<=, 6
  end

  # --- 3.1 枠・戻るリンク・ヘッダー ---

  test "back link points to the stock list with a name and focus ring" do
    get item_path(items(:milk))

    assert_select "[data-testid=item-detail] a[href=?][aria-label=?]", "/stocks", "備蓄一覧へ戻る" do |links|
      assert_includes links.first["class"].split, FOCUS_RING
      assert_select ".material-symbols-outlined[aria-hidden=true]", "arrow_back"
    end
  end

  test "header shows name, category, total quantity and nearest expiry" do
    get item_path(items(:milk))

    assert_select "[data-testid=item-detail-header]" do
      assert_select "h1", "牛乳"
      assert_select "[data-testid=item-detail-category]", "飲料"
      assert_select "[data-testid=item-detail-total]", text: /1 1\/4本/
      assert_select "[data-testid=item-detail-expiry][data-kind=expiry][data-tone=danger]", text: /残り2日/
      assert_select "[data-testid=item-detail-level][data-kind=level][data-tone=enough]", text: /十分/
    end
  end

  test "header shows 期限なし and the 在庫なし badge for an item without stocks" do
    get item_path(items(:rice))

    assert_select "[data-testid=item-detail-header]" do
      assert_select "[data-testid=item-detail-total]", text: /0kg/
      assert_select "[data-testid=item-detail-expiry]", 0
      assert_select "[data-testid=item-detail-no-expiry]", text: /期限なし/
      assert_select "[data-testid=item-detail-level][data-tone=out]", text: /在庫なし/
    end
  end

  test "header shows 残りわずか when at or below the threshold" do
    items(:water).update!(low_stock_threshold: 12)

    get item_path(items(:water))

    assert_select "[data-testid=item-detail-level][data-tone=low]", text: /残りわずか/
  end

  test "breakdown rows use the shared status badge" do
    get item_path(items(:milk))

    assert_select "[data-testid=item-breakdown-row] [data-testid=item-breakdown-expiry][data-kind=expiry]", 2
    assert_select "[data-testid=item-breakdown-row] [data-testid=item-breakdown-expiry][data-tone=danger]", text: /残り2日/
  end

  test "headings keep h1 then h2 order" do
    get item_path(items(:milk))

    assert_select "[data-testid=item-detail] h1", 1
    assert_select "[data-testid=item-detail] h2", minimum: 2
  end

  test "item name is escaped" do
    item = Item.create!(name: "<script>alert(1)</script>", category: :other)

    get item_path(item)

    assert_response :success
    assert_not_includes response.body, "<script>alert(1)</script>"
    assert_select "h1", "<script>alert(1)</script>"
  end

  # --- 3.2 内訳 ---

  test "breakdown lists one row per stock ordered by expiry" do
    get item_path(items(:milk))

    assert_select "section[data-testid=item-breakdown]" do
      assert_select "h2", "内訳"
      assert_select "[data-testid=item-breakdown-row]", 2 do |rows|
        assert_includes rows[0].text, "冷蔵庫"
        assert_includes rows[0].text, "1/4本"
        assert_includes rows[0].text, "残り2日"
        assert_includes rows[1].text, "1本"
        assert_includes rows[1].text, "残り7日"
      end
      assert_select "[data-testid=item-breakdown-empty]", 0
    end
  end

  test "breakdown row shows location / box" do
    get item_path(items(:water))

    assert_select "[data-testid=item-breakdown-row]", text: /押し入れ \/ 防災ボックス/
  end

  test "breakdown shows the empty state without stocks" do
    get item_path(items(:rice))

    assert_select "section[data-testid=item-breakdown]" do
      assert_select "[data-testid=item-breakdown-row]", 0
      assert_select "[data-testid=item-breakdown-empty]", text: /在庫はありません/
    end
  end

  # --- 3.3 アクション ---

  test "action buttons are inert placeholders with data hooks" do
    item = items(:milk)
    get item_path(item)

    assert_select "section[data-testid=item-actions]" do
      assert_select "h2", "操作"
      assert_select "button", 3
      { "use" => "使う", "restock" => "補充", "add_to_shopping_list" => "買い物に追加" }.each do |key, label|
        assert_select "button[type=button][aria-disabled=true][data-item-action=?][data-item-id=?][aria-describedby=item-actions-note]",
                      key, item.id.to_s, text: /#{label}/
      end
      assert_select "#item-actions-note", text: /準備中/
      assert_select "form", 0
      assert_select "a", 0
    end
  end

  test "action buttons show a focus ring" do
    get item_path(items(:milk))

    css_select("[data-testid=item-actions] button").each do |button|
      assert_includes button["class"].split, FOCUS_RING
    end
  end

  # --- 4.1 一覧カードからの導線 ---

  test "stock list cards link to the item detail and every link resolves" do
    get stocks_path

    hrefs = css_select("a[data-testid=stock-card-link]").map { |a| a["href"] }
    assert_includes hrefs, item_path(items(:milk))
    assert(hrefs.all? { |href| href.match?(%r{\A/items/\d+\z}) }, hrefs.inspect)

    hrefs.uniq.each do |href|
      get href
      assert_response :success, href
    end
  end
end
