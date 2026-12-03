require "test_helper"

# TICKET-025: ホームの実データのソース
class HomeDashboard::DatabaseSourceTest < ActiveSupport::TestCase
  TODAY = Date.new(2026, 12, 3)

  # 件数がカードの上限（期限 2・補充 2・しまい待ち 1）を超えるデータを用意する
  setup do
    ShoppingListItem.delete_all
    Stock.delete_all
    Item.delete_all

    @milk = item("牛乳", "本", 1)
    @yogurt = item("ヨーグルト", "個", nil)
    @curry = item("カレー", "個", nil)
    @water = item("保存水", "本", 6)
    @paper = item("トイレットペーパー", "ロール", 4)
    @soap = item("洗剤", "本", 1)
    @tea = item("麦茶", "袋", nil)

    stock(@milk, 0.25, expires_in: 2, location: locations(:fridge))
    stock(@yogurt, 2, expires_in: -1, location: locations(:closet), box: boxes(:closet_disaster_box))
    @curry_stock = stock(@curry, 3, expires_in: 5, created_at: 2.days.ago)
    stock(@water, 12, expires_in: 700, location: locations(:closet))
    stock(@paper, 0, location: locations(:fridge))
    @soap_stock = stock(@soap, 0.5, created_at: 1.day.ago)
    stock(@tea, 1, expires_in: 8, location: locations(:pantry))

    ShoppingListItem.create!(item: @paper)
    ShoppingListItem.create!(item: @milk, purchased_at: 1.day.ago)
  end

  def item(name, unit, threshold)
    Item.create!(name:, unit:, low_stock_threshold: threshold)
  end

  def stock(item, quantity, expires_in: nil, location: nil, box: nil, created_at: Time.current)
    Stock.create!(item:, quantity:, expires_on: expires_in && TODAY + expires_in, location:, box:, created_at:)
  end

  def source
    HomeDashboard::DatabaseSource.new(today: TODAY)
  end

  def filtered_count(key)
    StockFilter.new(key, today: TODAY).call(Stock.all).count
  end

  # --- サマリー -------------------------------------------------------------

  test "サマリーの件数は条件に当てはまる総数で、カードの上限に影響されない" do
    summary = source.summary

    assert_kind_of HomeDashboard::Summary, summary
    assert_equal 6, summary.in_stock_count, "在庫合計が正の品目（トイレットペーパーの 0 は除く）"
    assert_equal 3, summary.expiring_count, "期限切れ〜7 日（ヨーグルト・牛乳・カレー）"
    assert_equal 3, summary.restock_count, "要補充の在庫行（牛乳・トイレットペーパー・洗剤）"
    assert_equal 2, summary.unstored_count, "場所も箱も無い在庫行（カレー・洗剤）"
  end

  test "期限間近・要補充・しまい待ちの件数は絞り込み一覧の件数と一致する" do
    summary = source.summary

    assert_equal filtered_count("expiring"), summary.expiring_count
    assert_equal filtered_count("restock"), summary.restock_count
    assert_equal filtered_count("unstored"), summary.unstored_count
  end

  test "期限の基準日を固定できる" do
    later = HomeDashboard::DatabaseSource.new(today: TODAY + 3)

    # 3 日後には麦茶（8 日後）が 7 日以内に入る
    assert_equal 4, later.summary.expiring_count
  end

  # --- 期限が近いもの -------------------------------------------------------

  test "期限が近いもののカードは期限切れを含み、期限の近い順に 2 件" do
    cards = source.expiring_stocks

    assert_equal %w[ヨーグルト 牛乳], cards.map(&:name)
    assert(cards.all?(HomeDashboard::ExpiringStock))
  end

  test "期限カードは品目 id・数量・単位・場所（箱を含む）・残り日数を持つ" do
    yogurt, milk = source.expiring_stocks

    assert_equal @yogurt.id, yogurt.id
    assert_equal BigDecimal("2"), yogurt.quantity
    assert_equal "個", yogurt.unit
    assert_equal "押し入れ / 防災ボックス", yogurt.location_label
    assert_equal TODAY - 1, yogurt.expires_on
    assert_equal(-1, yogurt.days_left)

    assert_equal "冷蔵庫", milk.location_label
    assert_equal 2, milk.days_left
  end

  test "場所の無い期限カードは「場所未設定」と表示される" do
    Stock.where.not(item: @curry).update_all(expires_on: nil)

    assert_equal ["場所未設定"], source.expiring_stocks.map(&:location_label)
  end

  # --- 補充が必要なもの -----------------------------------------------------

  test "補充カードは要補充の品目を在庫合計の少ない順に 2 品目" do
    cards = source.restock_items

    assert_equal %w[トイレットペーパー 牛乳], cards.map(&:name)
    assert(cards.all?(HomeDashboard::RestockItem))
  end

  test "補充カードは品目 id・在庫合計・目安・単位を持つ" do
    paper, milk = source.restock_items

    assert_equal @paper.id, paper.id
    assert_equal 0, paper.quantity
    assert_equal 4, paper.threshold
    assert_equal "ロール", paper.unit
    assert_equal BigDecimal("0.25"), milk.quantity
    assert_equal 1, milk.threshold
  end

  test "在庫合計が同じ補充カードは品名順" do
    Stock.where(item: @milk).update_all(quantity: 0)

    # 日本語の並びは DB の照合順序に従う（Ruby の sort とは一致しない）
    assert_equal Item.where(id: [@paper.id, @milk.id]).order(:name).pluck(:name), source.restock_items.map(&:name)
  end

  test "目安の無い品目は目安 0 として扱う" do
    Stock.where(item: @tea).update_all(quantity: 0)
    Stock.where(item: [@paper, @milk]).update_all(quantity: 5)

    tea = source.restock_items.find { |card| card.name == "麦茶" }
    assert_equal 0, tea.threshold
  end

  test "補充カードは未購入の買い物リスト項目があるかを反映する（購入済みは数えない）" do
    by_name = source.restock_items.index_by(&:name)

    assert by_name.fetch("トイレットペーパー").in_shopping_list?
    assert_not by_name.fetch("牛乳").in_shopping_list?
  end

  # --- しまい待ち -----------------------------------------------------------

  test "しまい待ちのカードは登録の新しい順に 1 件" do
    cards = source.unstored_stocks

    assert_equal 1, cards.size
    card = cards.first
    assert_kind_of HomeDashboard::UnstoredStock, card
    assert_equal @soap.id, card.id
    assert_equal "洗剤", card.name
    assert_equal BigDecimal("0.5"), card.quantity
    assert_equal "本", card.unit
  end

  # --- 空の DB --------------------------------------------------------------

  test "データが無ければ件数 0 と空のカードを返す" do
    ShoppingListItem.delete_all
    Stock.delete_all
    Item.delete_all

    assert_equal HomeDashboard::Summary.new(in_stock_count: 0, expiring_count: 0, restock_count: 0, unstored_count: 0), source.summary
    assert_empty source.expiring_stocks
    assert_empty source.restock_items
    assert_empty source.unstored_stocks
  end
end
