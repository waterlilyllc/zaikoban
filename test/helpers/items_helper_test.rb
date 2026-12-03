require "test_helper"

# TICKET-008
class ItemsHelperTest < ActionView::TestCase
  test "item actions define the data-item-action contract in display order" do
    # 使う・補充は在庫ごとの操作として内訳の行に移した（TICKET-010）
    assert_equal %w[add_to_shopping_list], ItemsHelper::ITEM_ACTIONS.pluck(:key)
    assert_equal %w[買い物に追加], ItemsHelper::ITEM_ACTIONS.pluck(:label)
    assert(ItemsHelper::ITEM_ACTIONS.all? { |a| a[:icon].present? })
  end

  test "item_or_stocks_path points to the item detail when an id is given" do
    assert_equal "/items/7", item_or_stocks_path(7)
  end

  test "item_or_stocks_path falls back to the stock list without an id" do
    assert_equal "/stocks", item_or_stocks_path(nil)
  end

  test "stock actions map to the consumption and replenishment routes (TICKET-010)" do
    assert_equal %w[use restock], ItemsHelper::STOCK_ACTIONS.pluck(:key)
    assert_equal %w[使う 補充], ItemsHelper::STOCK_ACTIONS.pluck(:label)
    assert_equal ["/stocks/5/consumption", "/stocks/5/replenishment"], ItemsHelper::STOCK_ACTIONS.map { |a| public_send(a[:path], 5) }
  end

  test "stock_action_label starts with the visible label and names item, place and quantity" do
    entry = ItemBreakdown::StockEntry.new(stock_id: 1, quantity_label: "1/4本", expires_on: nil, expiry_badge: nil,
                                          item_name: "牛乳", place_name: "冷蔵庫", empty: false)

    assert_equal "使う：牛乳（冷蔵庫、1/4本）", stock_action_label("使う", entry)
  end
end
