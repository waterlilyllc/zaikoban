require "test_helper"
require "minitest/mock"

# TICKET-025: ホームの実データ表示（TICKET-003 のデモデータ表示を置き換え）
class HomeRealDataTest < ActionDispatch::IntegrationTest
  Source = Struct.new(:summary, :expiring_stocks, :restock_items, :unstored_stocks)

  def clear_inventory
    ShoppingListItem.delete_all
    Stock.delete_all
    Box.delete_all
    Location.delete_all
    Item.delete_all
  end

  def summary_count(testid)
    css_select("[data-testid=home-summary] [data-testid=#{testid}] dd").sole.text.strip.to_i
  end

  def card_hrefs(testid)
    css_select("a:has(> [data-testid=#{testid}])").map { |a| a["href"] }
  end

  def count_queries(&)
    count = 0
    callback = ->(*, payload) { count += 1 unless %w[SCHEMA TRANSACTION].include?(payload[:name]) }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record", &)
    count
  end

  # --- 実データへの切り替え -------------------------------------------------

  test "ホームは DB の品目・在庫を表示し、デモのデータソースは存在しない" do
    get "/"

    assert_response :success
    # フィクスチャ: 牛乳の在庫 2 件（残り 2 日・7 日）が期限間近
    assert_select "[data-testid=expiring-card] h3" do |names|
      assert_equal %w[牛乳 牛乳], names.map { |n| n.text.strip }
    end
    assert_equal 2, summary_count("summary-expiring")
    assert_not defined?(HomeDashboard::DemoSource), "DemoSource は実行経路から削除する"
  end

  test "カードは品目の詳細へ遷移する" do
    unstored = Stock.create!(item: items(:tissue), quantity: 2)
    stocks(:milk_fridge_new).update!(quantity: 0) # 牛乳の合計 0.25 ≤ 目安 1 → 要補充

    get "/"

    assert_equal [item_path(items(:milk))] * 2, card_hrefs("expiring-card")
    assert_equal [item_path(items(:milk))], card_hrefs("restock-card")
    assert_equal [item_path(unstored.item)], card_hrefs("unstored-card")
  end

  # --- 件数と「すべて見る」の一致 -------------------------------------------

  test "seed のデータで、ホームの件数は各「すべて見る」の絞り込み一覧のカード数と一致する" do
    clear_inventory
    DemoSeed.call(env: ActiveSupport::EnvironmentInquirer.new("development"), allow: nil)
    # seed にはしまい待ちが無いため、場所も箱も無い在庫を足して 0 件同士の一致にしない
    Stock.create!(item: Item.find_by!(name: "卵"), quantity: 4)

    get "/"
    counts = %w[summary-expiring summary-restock summary-unstored].index_with { |testid| summary_count(testid) }
    see_all = {
      "summary-expiring" => "home-expiring", "summary-restock" => "home-restock", "summary-unstored" => "home-unstored"
    }.transform_values { |section| css_select("section[data-testid=#{section}] a[href^='/stocks?filter=']").sole["href"] }

    see_all.each do |testid, href|
      get href
      assert_response :success
      assert_equal counts.fetch(testid), css_select("[data-testid=stock-card]").size, "#{testid} と #{href} の件数が一致しない"
      assert_operator counts.fetch(testid), :>, 0, "#{testid} は 0 件同士の一致にしない"
    end
  end

  # --- 空の DB・性能 --------------------------------------------------------

  test "品目・在庫が無くても、件数 0 と各セクションの空状態で表示する" do
    clear_inventory

    get "/"

    assert_response :success
    %w[summary-in-stock summary-expiring summary-restock summary-unstored].each do |testid|
      assert_equal 0, summary_count(testid), testid
    end
    %w[home-expiring home-restock home-unstored].each do |testid|
      assert_select "section[data-testid=?] [data-testid=section-empty]", testid, "該当するものはありません"
    end
  end

  test "データを増やしてもクエリ数は一定" do
    # 期限（箱あり）・補充・しまい待ちの全カードが出る状態を基準にする
    # （カードが 0 件だと事前読み込みのクエリ自体が出ないため、基準が小さくなる）
    add_items = lambda do |range|
      range.each do |i|
        item = Item.create!(name: "追加品目#{i}", unit: "個", low_stock_threshold: 10)
        Stock.create!(item:, quantity: 1, expires_on: Date.current + (i % 5), location: locations(:closet), box: boxes(:closet_disaster_box))
        Stock.create!(item:, quantity: 1)
        ShoppingListItem.create!(item:)
      end
    end
    add_items.call(0...2)
    get "/" # 初回のスキーマ読み込み等を除外する
    before = count_queries { get "/" }

    add_items.call(2...10)
    after = count_queries { get "/" }

    assert_response :success
    assert_select "[data-testid=expiring-card]", 2
    assert_select "[data-testid=restock-card]", 2
    assert_select "[data-testid=unstored-card]", 1
    assert_equal before, after
  end
end
