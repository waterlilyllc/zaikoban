require "test_helper"

# TICKET-008: アイテム詳細画面 /items/:id
class ItemsControllerTest < ActionDispatch::IntegrationTest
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
      # 場所・箱が増えても同じクエリ数（TICKET-009）
      extra_location = Location.create!(name: "追加の場所#{i}")
      Stock.create!(item:, location: extra_location, box: Box.create!(name: "追加の箱#{i}", location: extra_location), quantity: 1)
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

  test "breakdown entries use the shared status badge or say 期限なし" do
    get item_path(items(:milk))

    assert_select "[data-testid=item-breakdown-stock] [data-testid=item-breakdown-expiry][data-kind=expiry]", 2
    assert_select "[data-testid=item-breakdown-stock] [data-testid=item-breakdown-expiry][data-tone=danger]", text: /残り2日/

    get item_path(items(:tissue))

    assert_select "[data-testid=item-breakdown-stock] [data-testid=item-breakdown-expiry]", 0
    assert_select "[data-testid=item-breakdown-stock] [data-testid=item-breakdown-no-expiry]", text: "期限なし"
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

  # --- 3.2 内訳（TICKET-009: 場所 → 箱 → 在庫） ---

  def location_sections
    css_select("section[data-testid=item-breakdown] [data-testid=item-breakdown-location]")
  end

  test "breakdown groups stocks under a labelled location section with subtotal" do
    get item_path(items(:milk))

    assert_select "section[data-testid=item-breakdown]" do
      assert_select "h2", "内訳"
      assert_select "[data-testid=item-breakdown-empty]", 0
    end
    section = location_sections.sole
    heading_id = section["aria-labelledby"]
    assert_equal "section", section.name
    assert_select section, "h3##{heading_id}", text: /冷蔵庫/
    assert_select section, "h3 .material-symbols-outlined[aria-hidden=true]", "kitchen"
    assert_select section, "[data-testid=item-breakdown-subtotal]", text: /小計\s*1 1\/4本/
    assert_select section, "ul > li[data-testid=item-breakdown-stock]", 2 do |rows|
      assert_includes rows[0].text, "1/4本"
      assert_includes rows[0].text, "残り2日"
      assert_includes rows[1].text, "1本"
      assert_includes rows[1].text, "残り7日"
    end
  end

  test "boxes are labelled sub-sections of their location" do
    get item_path(items(:water))

    section = location_sections.sole
    assert_select section, "h3", text: /押し入れ/
    assert_select section, "section[data-testid=item-breakdown-box]", 1 do |boxes|
      assert_select boxes.first, "h4##{boxes.first['aria-labelledby']}", text: /防災ボックス/
      assert_select boxes.first, "[data-testid=item-breakdown-subtotal]", text: /小計\s*12本/
      assert_select boxes.first, "ul > li[data-testid=item-breakdown-stock]", 1
    end
  end

  test "locations are ordered by name, boxless stocks precede boxes, unset comes last" do
    item = items(:water)
    Stock.create!(item:, location: locations(:closet), quantity: 2)
    Stock.create!(item:, location: locations(:pantry), box: boxes(:pantry_food_box), quantity: 1)
    Stock.create!(item:, quantity: 4)

    get item_path(item)

    names = location_sections.map { |s| s.at_css("h3 > span:not(.material-symbols-outlined)").text.strip }
    expected = [locations(:closet).name, locations(:pantry).name].sort + ["場所未設定"]
    assert_equal expected, names

    closet = location_sections.find { |s| s.at_css("h3").text.include?("押し入れ") }
    children = closet.css("[data-testid=item-breakdown-stock], [data-testid=item-breakdown-box]").map { |n| n["data-testid"] }
    assert_equal "item-breakdown-stock", children.first
    assert_match(/小計\s*14本/, closet.at_css("[data-testid=item-breakdown-subtotal]").text) # 箱の中を含む場所の小計

    unset = location_sections.last
    assert_select unset, "[data-testid=item-breakdown-box]", 0
    assert_select unset, "[data-testid=item-breakdown-subtotal]", text: /4本/
  end

  test "heading ids are unique on the page" do
    item = items(:water)
    Stock.create!(item:, location: locations(:pantry), box: boxes(:pantry_food_box), quantity: 1)
    Stock.create!(item:, quantity: 1)

    get item_path(item)

    ids = css_select("[id]").map { |n| n["id"] }
    assert_equal ids.uniq, ids
  end

  test "location and box names are escaped" do
    location = Location.create!(name: "<b>棚</b>")
    box = Box.create!(name: "<i>箱</i>", location:)
    Stock.create!(item: items(:rice), location:, box:, quantity: 1)

    get item_path(items(:rice))

    assert_not_includes response.body, "<b>棚</b>"
    assert_not_includes response.body, "<i>箱</i>"
    assert_select "h3", text: /<b>棚<\/b>/
    assert_select "h4", text: /<i>箱<\/i>/
  end

  test "breakdown shows the empty state without stocks" do
    get item_path(items(:rice))

    assert_select "section[data-testid=item-breakdown]" do
      assert_select "[data-testid=item-breakdown-location]", 0
      assert_select "[data-testid=item-breakdown-empty]", text: /在庫はありません/
    end
  end

  # --- 3.3 アクション ---

  test "the actions area only offers adding to the shopping list (use / restock moved to each stock row, TICKET-010)" do
    item = items(:milk)
    get item_path(item)

    assert_select "section[data-testid=item-actions]" do
      assert_select "h2", "操作"
      assert_select "[data-item-action]", 1
      assert_select "[data-item-action=add_to_shopping_list][data-item-id=?]", item.id.to_s, 1
      assert_select "[aria-disabled]", 0
      assert_select "#item-actions-note", 0
    end
  end

  # --- 使う・補充（TICKET-010） ---

  test "each stock row has use and restock buttons posting to the stock" do
    ActionController::Base.allow_forgery_protection = true
    stock = stocks(:milk_fridge_opened)

    get item_path(items(:milk))

    row = css_select("[data-testid=item-breakdown-stock][data-stock-id='#{stock.id}']").sole
    { "use" => stock_consumption_path(stock), "restock" => stock_replenishment_path(stock) }.each do |action, path|
      form = row.at_css("form[action='#{path}'][method=post]")
      assert form, action
      assert form.at_css("input[type=hidden][name=authenticity_token]"), action
      button = form.at_css("button[type=submit][data-stock-action=#{action}][data-stock-id='#{stock.id}']")
      assert button, action
      assert_includes button["class"].split, "min-h-11", action
      assert_includes button["class"].split, FOCUS_RING, action
    end
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  test "row buttons have accessible names with item, place and quantity" do
    get item_path(items(:water))

    row = css_select("[data-testid=item-breakdown-stock]").sole
    # aria-label は見えているラベル（使う / 補充）で始める（label in name）
    assert_equal ["使う：保存水 2L（押し入れ / 防災ボックス、12本）", "補充：保存水 2L（押し入れ / 防災ボックス、12本）"],
                 row.css("button").map { |b| b["aria-label"] }
    assert_equal %w[使う 補充], row.css("button").map { |b| b.css("span:not(.material-symbols-outlined)").text.strip }
  end

  test "use is marked aria-disabled on an empty stock but restock stays enabled" do
    stock = Stock.create!(item: items(:rice), location: locations(:pantry), quantity: 0)

    get item_path(items(:rice))

    row = css_select("[data-testid=item-breakdown-stock][data-stock-id='#{stock.id}']").sole
    assert_equal "true", row.at_css("button[data-stock-action=use]")["aria-disabled"]
    assert_nil row.at_css("button[data-stock-action=restock]")["aria-disabled"]
  end

  test "using from the detail page returns to it with a toast" do
    stock = stocks(:water_disaster_box)
    get item_path(stock.item)

    post stock_consumption_path(stock), headers: { "Referer" => "http://www.example.com#{item_path(stock.item)}" }

    assert_redirected_to item_path(stock.item)
    follow_redirect!
    assert_select "[data-testid=toast][data-toast-type=notice] p", "保存水 2Lを1本使いました（残り 11本）"
    assert_select "[data-testid=item-breakdown-stock][data-stock-id='#{stock.id}']", text: /11本/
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
