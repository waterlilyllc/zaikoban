require "test_helper"

# TICKET-008: アイテム詳細画面の表示値
class ItemDetailPresenterTest < ActiveSupport::TestCase
  fixtures :all

  def present(item_name, today: Date.current)
    item = Item.includes(stocks: [:location, { box: :location }]).find(items(item_name).id)
    ItemDetailPresenter.new(item, today:)
  end

  def row_for(stock, unit: "本", today: Date.current)
    ItemDetailPresenter::BreakdownRow.from(stock, unit:, today:)
  end

  # --- 1.1 内訳行 ---

  test "row joins location and box names" do
    row = row_for(stocks(:water_disaster_box))

    assert_equal "押し入れ / 防災ボックス", row.location_name
    assert_equal stocks(:water_disaster_box).id, row.stock_id
  end

  test "row uses the location icon or the default icon" do
    assert_equal "kitchen", row_for(stocks(:milk_fridge_new)).location_icon
    assert_equal "location_on", row_for(stocks(:water_disaster_box)).location_icon
  end

  test "row falls back to the box location when the stock has no location" do
    stock = Stock.new(item: items(:water), box: boxes(:pantry_food_box), quantity: 1)

    assert_equal "パントリー / 食品ストック箱", row_for(stock).location_name
    assert_equal "shelves", row_for(stock).location_icon
  end

  test "row shows 場所未設定 without location and box" do
    stock = Stock.new(item: items(:water), quantity: 1)

    assert_equal "場所未設定", row_for(stock).location_name
    assert_equal "location_on", row_for(stock).location_icon
  end

  test "row formats quantity with unit and fractions" do
    assert_equal "1/4本", row_for(stocks(:milk_fridge_opened)).quantity_label
    assert_equal "3", row_for(stocks(:tissue_no_expiry), unit: nil).quantity_label
  end

  test "row has the shared expiry badge" do
    row = row_for(stocks(:milk_fridge_opened))

    assert_equal StockStatus.expiry_badge(2), row.expiry_badge
    assert_equal Date.current + 2, row.expires_on
  end

  test "row without expiry has no badge" do
    row = row_for(stocks(:tissue_no_expiry), unit: "箱")

    assert_nil row.expiry_badge
    assert_nil row.expires_on
  end

  # --- 1.2 ヘッダー ---

  test "header values for an item with stocks" do
    detail = present(:milk)

    assert_equal items(:milk).id, detail.id
    assert_equal "牛乳", detail.name
    assert_equal "飲料", detail.category_label
    assert_equal "1 1/4本", detail.total_quantity_label
    assert_equal StockStatus.expiry_badge(2), detail.expiry_badge
    assert_equal :enough, detail.level_badge.tone
  end

  test "item without expiry has no expiry badge" do
    detail = present(:tissue)

    assert_nil detail.expiry_badge
  end

  test "item without stocks" do
    detail = present(:rice)

    assert_equal "0kg", detail.total_quantity_label
    assert_nil detail.expiry_badge
    assert_equal "食品", detail.category_label
    assert_equal :out, detail.level_badge.tone
    assert_equal "在庫なし", detail.level_badge.text
    assert_empty detail.breakdown_rows
  end

  test "level badge is 残りわずか when total is at or below the threshold, matching Item#low_stock?" do
    items(:water).update!(low_stock_threshold: 12)
    detail = present(:water)

    assert_equal :low, detail.level_badge.tone
    assert_equal "残りわずか", detail.level_badge.text
    assert_predicate items(:water).reload, :low_stock?
  end

  test "expired stock is labelled 期限切れ" do
    detail = present(:milk, today: Date.current + 3)

    assert_equal "期限切れ", detail.expiry_badge.text
    assert_equal :danger, detail.expiry_badge.tone
  end

  test "breakdown rows are ordered by expiry with undated stocks last" do
    Stock.create!(item: items(:milk), quantity: 2)
    Stock.create!(item: items(:milk), location: locations(:pantry), quantity: 1, expires_on: Date.current + 1)

    rows = present(:milk).breakdown_rows

    assert_equal [Date.current + 1, Date.current + 2, Date.current + 7, nil], rows.map(&:expires_on)
    assert_equal "場所未設定", rows.last.location_name
  end

  test "presenter no longer carries its own tone or low-stock logic" do
    detail = present(:milk)

    %i[expiry_tone expiry_label low_stock?].each { |m| assert_not_respond_to detail, m }
    %i[expiry_tone expiry_label].each { |m| assert_not_respond_to detail.breakdown_rows.first, m }
  end

  test "computing values does not query once stocks are loaded" do
    item = Item.includes(stocks: [:location, { box: :location }]).find(items(:water).id)
    detail = ItemDetailPresenter.new(item)
    queries = []
    callback = ->(*, payload) { queries << payload[:sql] unless %w[SCHEMA TRANSACTION].include?(payload[:name]) }

    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
      %i[name category_label total_quantity_label expiry_badge level_badge].each { |m| detail.public_send(m) }
      detail.breakdown_rows.each(&:location_name)
    end

    assert_empty queries
  end
end
