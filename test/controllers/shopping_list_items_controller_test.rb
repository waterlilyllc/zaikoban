require "test_helper"

class ShoppingListItemsControllerTest < ActionDispatch::IntegrationTest
  # --- ルーティング ---------------------------------------------------------

  test "/shopping_list は shopping_list_items#index に解決する" do
    assert_routing "/shopping_list", controller: "shopping_list_items", action: "index"
    assert_equal "/shopping_list", shopping_list_items_path
  end

  test "買い物リストは一覧と追加（TICKET-017）のみをルーティングする" do
    actions = Rails.application.routes.routes
      .select { |r| r.defaults[:controller] == "shopping_list_items" }
      .map { |r| r.defaults[:action] }
    assert_equal %w[create index], actions.uniq.sort
  end

  test "既存のルートを維持する" do
    assert_routing "/", controller: "home", action: "index"
    assert_routing "/stocks", controller: "stocks", action: "index"
    assert_routing "/up", controller: "rails/health", action: "show"
  end

  # --- 応答 -----------------------------------------------------------------

  test "GET /shopping_list は 200 で HTML を返し、タイトルは「買い物リスト - 在庫番」" do
    get shopping_list_items_path
    assert_response :success
    assert_equal "text/html", response.media_type
    assert_select "title", "買い物リスト - 在庫番"
  end

  test "ホームのボトムナビの「買い物」から買い物リストへ遷移できる" do
    get root_path
    assert_select "nav[data-testid=home-bottom-nav] a[href=?]", shopping_list_items_path, text: /買い物/
  end

  # --- 実データの表示 -------------------------------------------------------

  def names_in(key)
    css_select("section[data-testid=shopping-list-section-#{key}] [data-testid=shopping-list-item-name]").map { |e| e.text.strip }
  end

  setup { ShoppingListItem.delete_all }

  test "未購入は登録順、購入済みは購入日時の新しい順に表示する" do
    milk = Item.create!(name: "テスト牛乳", unit: "本")
    ShoppingListItem.create!(name: "先に登録", created_at: 2.days.ago)
    ShoppingListItem.create!(name: "後に登録", item: milk, created_at: 1.day.ago)
    ShoppingListItem.create!(name: "古い購入", purchased_at: 3.days.ago)
    ShoppingListItem.create!(name: "新しい購入", purchased_at: 1.hour.ago)

    get shopping_list_items_path

    assert_equal %w[先に登録 後に登録], names_in("unpurchased")
    assert_equal %w[新しい購入 古い購入], names_in("purchased")
    assert_select "#shopping-list-unpurchased-heading", text: /2件/
  end

  test "購入済みは最新 20 件までを表示する" do
    25.times { |i| ShoppingListItem.create!(name: "購入#{i}", purchased_at: i.hours.ago) }

    get shopping_list_items_path

    assert_equal ShoppingListItemsController::PURCHASED_LIMIT, 20
    assert_equal (0...20).map { |i| "購入#{i}" }, names_in("purchased")
  end

  test "項目が無ければ両セクションに空状態を表示する" do
    get shopping_list_items_path
    assert_select "[data-testid=shopping-list-unpurchased-empty]", 1
    assert_select "[data-testid=shopping-list-purchased-empty]", 1
  end

  test "紐づく Item の在庫と少なめを表示し、数量は Item の単位で表示する" do
    item = Item.create!(name: "テスト牛乳", unit: "本", low_stock_threshold: 1)
    item.stocks.create!(quantity: 0.25)
    ShoppingListItem.create!(item:, quantity: 2)

    get shopping_list_items_path

    assert_select "[data-testid=shopping-list-item-quantity]", "2本"
    assert_select "[data-testid=shopping-list-item-stock][data-low-stock=true]", text: /在庫 1\/4本/
  end

  # --- 性能 -----------------------------------------------------------------

  test "項目数を増やしても SQL クエリ数は一定（N+1 なし）" do
    create_entries = lambda do |n|
      n.times do |i|
        item = Item.create!(name: "品目#{SecureRandom.hex(4)}", unit: "個")
        item.stocks.create!(quantity: i + 1)
        ShoppingListItem.create!(item:, quantity: 1)
        ShoppingListItem.create!(item:, quantity: 1, purchased_at: i.hours.ago)
      end
    end

    create_entries.call(2)
    few = count_queries { get shopping_list_items_path }
    create_entries.call(6)
    many = count_queries { get shopping_list_items_path }

    assert_equal few, many, "項目数に応じてクエリ数が増えている（#{few} → #{many}）"
  end

  private

  def count_queries(&block)
    count = 0
    # クエリキャッシュのヒットも数える（IN 句の並びによってキャッシュ有無が変わり件数が揺れるため）
    callback = ->(*, payload) { count += 1 unless payload[:name].in?(%w[SCHEMA TRANSACTION]) }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record", &block)
    count
  end
end
