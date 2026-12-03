require "test_helper"

# TICKET-008
class ItemsHelperTest < ActionView::TestCase
  test "item actions define the data-item-action contract in display order" do
    assert_equal %w[use restock add_to_shopping_list], ItemsHelper::ITEM_ACTIONS.pluck(:key)
    assert_equal %w[使う 補充 買い物に追加], ItemsHelper::ITEM_ACTIONS.pluck(:label)
    assert(ItemsHelper::ITEM_ACTIONS.all? { |a| a[:icon].present? })
  end

  test "item_or_stocks_path points to the item detail when an id is given" do
    assert_equal "/items/7", item_or_stocks_path(7)
  end

  test "item_or_stocks_path falls back to the stock list without an id" do
    assert_equal "/stocks", item_or_stocks_path(nil)
  end
end
