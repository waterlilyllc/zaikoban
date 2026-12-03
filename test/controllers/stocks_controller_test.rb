require "test_helper"

class StocksControllerTest < ActionDispatch::IntegrationTest
  fixtures :all

  test "/stocks resolves to stocks#index" do
    assert_routing "/stocks", controller: "stocks", action: "index"
  end

  test "stocks_path helper points to /stocks" do
    assert_equal "/stocks", stocks_path
  end

  test "existing root and health check routes are preserved" do
    assert_routing "/", controller: "home", action: "index"
    assert_routing "/up", controller: "rails/health", action: "show"
  end

  test "only index and new are routed for stocks (TICKET-008 removed the show placeholder)" do
    stock_actions = Rails.application.routes.routes
      .select { |r| r.defaults[:controller] == "stocks" }
      .map { |r| r.defaults[:action] }
    assert_equal %w[index new], stock_actions.uniq.sort
  end

  test "/stocks/new resolves to the placeholder action" do
    assert_routing "/stocks/new", controller: "stocks", action: "new"
    assert_equal "/stocks/new", new_stock_path
  end

  test "/stocks/:id is no longer routed" do
    assert_not_respond_to self, :stock_path
    get "/stocks/1"
    assert_response :not_found
  end

  test "GET /stocks responds with 200 OK as HTML" do
    get stocks_path
    assert_response :success
    assert_equal "text/html", response.media_type
  end

  BLOCK_TEST_IDS = %w[
    stock-list-header
    stock-list-search
    stock-list-categories
    stock-list
    stock-list-fab
    stock-list-bottom-nav
  ].freeze

  test "GET /stocks renders root container with FIX body classes (without md:hidden)" do
    get stocks_path
    assert_select "[data-testid=stock-list-root]" do |roots|
      classes = roots.first["class"].split
      %w[bg-surface text-on-surface font-body antialiased min-h-screen flex flex-col relative pb-28 max-w-md mx-auto].each do |klass|
        assert_includes classes, klass
      end
      assert_not_includes classes, "md:hidden"
    end
  end

  test "GET /stocks renders all blocks in FIX order" do
    get stocks_path
    BLOCK_TEST_IDS.each do |id|
      assert_select "[data-testid=stock-list-root] [data-testid=?]", id, count: 1
    end
    positions = BLOCK_TEST_IDS.map { |id| response.body.index(%(data-testid="#{id}")) }
    assert_equal positions.sort, positions, "blocks must appear in FIX order"
  end

  test "GET /stocks list container is the main landmark" do
    get stocks_path
    assert_select "main[data-testid=stock-list]"
  end

  test "header shows the 備蓄 heading and a back link to home" do
    get stocks_path
    assert_select "header[data-testid=stock-list-header]" do
      assert_select "h1", "備蓄"
      assert_select "a[href=?][aria-label=?]", root_path, "戻る" do
        assert_select "span.material-symbols-outlined", "arrow_back"
      end
    end
    assert_select "header[data-testid=stock-list-header][class*=?]", "sticky"
  end

  test "search bar is a GET form search landmark with a labelled text input" do
    get stocks_path
    assert_select "form[data-testid=stock-list-search][role=search][action=?][method=get]", stocks_path do
      assert_select "span.material-symbols-outlined", "search"
      assert_select "label[for=stock-search-q]", "備蓄を検索"
      assert_select "input#stock-search-q[type=text][name=q][placeholder=?][enterkeyhint=search]", "何を探しますか？"
      assert_select "button[type=submit]", "検索"
    end
    assert_select "[data-testid=stock-list-search] input[name=authenticity_token]", 0
    assert_select "input#stock-search-q[autofocus]", 0
    assert_select "input#stock-search-q[value]", 0
    assert_select "[data-testid=stock-search-clear]", 0
    assert_select "[data-testid=stock-search-status]", 0
  end

  # --- TICKET-007: 検索 ---

  test "GET /stocks?q= filters cards by item name and keeps expiry order" do
    get stocks_path(q: "牛乳")
    assert_equal %w[牛乳 牛乳], card_names
  end

  test "search trims full-width spaces and ignores ASCII case" do
    Stock.create!(item: Item.create!(name: "Coffee"), quantity: 1)
    get stocks_path(q: "　coffee　")
    assert_equal ["Coffee"], card_names
    assert_select "input#stock-search-q[value=?]", "coffee"
  end

  test "search keeps the query in the input and offers a clear link" do
    get stocks_path(q: "牛乳")
    assert_select "input#stock-search-q[value=?]", "牛乳"
    assert_select "a[data-testid=stock-search-clear][href=?][aria-label=?]", stocks_path, "検索条件をクリア" do
      assert_select "span.material-symbols-outlined", "close"
    end
  end

  test "search clear links show the shared keyboard focus ring" do
    get stocks_path(q: "存在しない品")
    assert_select "a[data-testid=stock-search-clear][class*=?]", "focus-visible:outline-primary"
    assert_select "[data-testid=stock-list-no-results] a[class*=?]", "focus-visible:outline-primary"
  end

  test "search shows the query and result count in a status region" do
    get stocks_path(q: "牛乳")
    assert_select "[data-testid=stock-search-status][role=status]", "「牛乳」の検索結果 2件"
  end

  test "blank query shows all stocks without status or clear link" do
    get stocks_path(q: "　 ")
    assert_equal 4, card_names.size
    assert_select "[data-testid=stock-search-status]", 0
    assert_select "[data-testid=stock-search-clear]", 0
  end

  test "search with no match shows the no-results state instead of the no-stocks state" do
    get stocks_path(q: "存在しない品")
    assert_empty card_names
    assert_select "[data-testid=stock-list-empty]", 0
    assert_select "main[data-testid=stock-list] [data-testid=stock-list-no-results]", 1 do
      assert_select "span.material-symbols-outlined[aria-hidden=true]", "search_off"
      assert_select "p", text: "「存在しない品」に一致する備蓄はありません"
      assert_select "a[href=?]", stocks_path, text: "検索をクリア"
    end
    assert_select "[data-testid=stock-search-status]", "「存在しない品」の検索結果 0件"
  end

  test "search query is HTML-escaped everywhere it is shown" do
    get stocks_path(q: "<script>x</script>")
    assert_not_includes response.body, "<script>x</script>"
    assert_select "[data-testid=stock-search-status]", "「<script>x</script>」の検索結果 0件"
    assert_select "input#stock-search-q[value=?]", "<script>x</script>"
  end

  test "focus=search autofocuses the search input" do
    get stocks_path(focus: "search")
    assert_select "input#stock-search-q[autofocus]", 1
  end

  test "other focus values do not autofocus" do
    get stocks_path(focus: "other")
    assert_select "input#stock-search-q[autofocus]", 0
  end

  test "unsupported filter param is ignored" do
    get stocks_path(filter: "expiring", q: "牛乳")
    assert_response :success
    assert_equal %w[牛乳 牛乳], card_names
  end

  test "non-string q is treated as no search" do
    get stocks_path, params: { q: ["牛乳"] }
    assert_response :success
    assert_equal 4, card_names.size
    get stocks_path, params: { q: { a: "牛乳" } }
    assert_response :success
    assert_equal 4, card_names.size
  end

  test "search does not introduce N+1 queries" do
    add = ->(i) { Stock.create!(item: Item.create!(name: "追加品#{i}"), quantity: 1, box: boxes(:closet_disaster_box), location: locations(:closet)) }
    add.call(0)
    baseline = count_queries { get stocks_path(q: "追加品") }.size
    (1..3).each(&add)
    assert_equal baseline, count_queries { get stocks_path(q: "追加品") }.size
    assert_equal 4, card_names.size
  end

  test "category chips render five buttons in FIX order with すべて pressed" do
    get stocks_path
    assert_select "[data-testid=stock-list-categories][class*=?]", "hide-scrollbar"
    chips = css_select("[data-testid=stock-list-categories] button")
    assert_equal %w[すべて 食品 日用品 飲料 防災], chips.map { |c| c.text.strip }
    assert chips.all? { |c| c["type"] == "button" }, "every chip must be type=button"
    assert_equal %w[true false false false false], chips.map { |c| c["aria-pressed"] }
    assert_includes chips.first["class"].split, "bg-primary-container"
    chips.drop(1).each { |c| assert_includes c["class"].split, "bg-surface-container-high" }
  end

  test "FAB is a labelled link to the add form (TICKET-004)" do
    get stocks_path
    assert_select "a[href=?][data-testid=stock-list-fab][aria-label=?]", "/stocks/new", "備蓄を追加" do
      assert_select "span.material-symbols-outlined", "add"
    end
  end

  test "bottom nav has four items with 備蓄一覧 as the current page" do
    get stocks_path
    items = css_select("nav[data-testid=stock-list-bottom-nav] a")
    assert_equal %w[ホーム 備蓄一覧 履歴 設定], items.map { |a| a.css("span").last.text.strip }
    assert_equal %w[home inventory_2 history settings],
      items.map { |a| a.at_css("span.material-symbols-outlined").text.strip }
    assert_select "nav[data-testid=stock-list-bottom-nav][aria-label=?]", "メインナビゲーション" do
      assert_select "a[href=?]", root_path, text: /ホーム/
      assert_select "a[href=?][aria-current=page]", stocks_path, text: /備蓄一覧/
      assert_select "a[aria-current]", 1
      assert_select "a[aria-current=page] span.icon-filled", "inventory_2"
      assert_select "span.icon-filled", 1
    end
  end

  # --- TICKET-007: 実データ ---

  def card_names
    css_select("main[data-testid=stock-list] article[data-testid=stock-card] h2").map { |h| h.text.strip }
  end

  test "GET /stocks renders stored stocks ordered by expiry with no-expiry last" do
    get stocks_path

    assert_equal ["牛乳", "牛乳", "保存水 2L", "ティッシュペーパー"], card_names
    assert_select "[data-testid=stock-list-empty]", 0
    assert_select "[data-testid=stock-list-no-results]", 0
    assert_select "article span", text: "冷蔵庫"
    assert_select "article span", text: "押し入れ / 防災ボックス"
    assert_select "article span", text: "1/4本"
    assert_select "[data-testid=stock-card-expiry][data-tone=danger]", text: /残り2日/
    assert_select "a[data-testid=stock-card-link][aria-label=?]", "牛乳の詳細"
  end

  test "GET /stocks shows the no-stocks empty state when nothing is stored" do
    Stock.delete_all
    get stocks_path

    assert_select "main[data-testid=stock-list] [data-testid=stock-list-empty]", 1
    assert_select "[data-testid=stock-list-no-results]", 0
    assert_select "[data-testid=stock-search-status]", 0
  end

  def count_queries(&block)
    queries = []
    callback = ->(*, payload) { queries << payload[:sql] unless payload[:name] == "SCHEMA" || payload[:cached] }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record", &block)
    queries
  end

  test "GET /stocks loads associations without N+1 queries" do
    baseline = count_queries { get stocks_path }.size

    pantry = locations(:pantry)
    box = boxes(:pantry_food_box)
    5.times do |i|
      item = Item.create!(name: "追加品#{i}", unit: "個")
      Stock.create!(item:, quantity: i + 1, location: pantry, box:, expires_on: Date.current + i)
    end

    assert_equal baseline, count_queries { get stocks_path }.size
    assert_equal 9, card_names.size
  end

  test "GET /stocks sets the page title to 備蓄一覧 - 在庫番" do
    get stocks_path
    assert_select "title", "備蓄一覧 - 在庫番"
  end

  test "GET / keeps the default home title" do
    get root_path
    assert_select "title", "在庫番 - ホーム"
  end

  test "GET /stocks uses the shared application layout" do
    get stocks_path
    assert_select "html[lang=ja]"
    assert_select "script[src*=?]", "cdn.tailwindcss.com"
  end
end
