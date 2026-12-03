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
end
