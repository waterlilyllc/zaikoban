require "test_helper"

# TICKET-008: アイテム詳細画面の表示値
class ItemDetailPresenterTest < ActiveSupport::TestCase
  fixtures :all

  def present(item_name, today: Date.current)
    item = Item.includes(stocks: [:location, { box: :location }]).find(items(item_name).id)
    ItemDetailPresenter.new(item, today:)
  end

  # 内訳のまとめ（場所 → 箱 → 在庫）は ItemBreakdownTest、場所名・アイコンは LocationLabelTest で検証する（TICKET-009）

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
    assert_empty detail.breakdown_groups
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

  test "breakdown groups come from ItemBreakdown over the loaded stocks (TICKET-009)" do
    groups = present(:water).breakdown_groups

    assert_equal ["押し入れ"], groups.map(&:name)
    assert_equal ["防災ボックス"], groups.first.boxes.map(&:name)
    assert_equal "12本", groups.first.subtotal_label
  end

  test "flat breakdown rows are gone" do
    assert_not_respond_to present(:milk), :breakdown_rows
    assert_not defined?(ItemDetailPresenter::BreakdownRow)
  end

  test "presenter no longer carries its own tone or low-stock logic" do
    detail = present(:milk)

    %i[expiry_tone expiry_label low_stock?].each { |m| assert_not_respond_to detail, m }
  end

  test "computing values does not query once stocks are loaded" do
    item = Item.includes(stocks: [:location, { box: :location }]).find(items(:water).id)
    detail = ItemDetailPresenter.new(item)
    queries = []
    callback = ->(*, payload) { queries << payload[:sql] unless %w[SCHEMA TRANSACTION].include?(payload[:name]) }

    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
      %i[name category_label total_quantity_label expiry_badge level_badge].each { |m| detail.public_send(m) }
      detail.breakdown_groups.each { |g| g.boxes.each(&:name) }
    end

    assert_empty queries
  end
end
