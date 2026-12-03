require "test_helper"

# TICKET-017: 補充カードの「買い物リストに入っているか」
class HomeDashboard::RestockItemShoppingTest < ActiveSupport::TestCase
  def build(**attrs)
    HomeDashboard::RestockItem.new(id: 3, name: "米", quantity: 1, threshold: 2, unit: "袋", **attrs)
  end

  test "既定では買い物リストに入っていない（既存のデータソースはそのまま動く）" do
    item = build

    assert_equal false, item.in_shopping_list
    assert_not item.in_shopping_list?
  end

  test "データソースが判定結果を埋められる" do
    assert build(in_shopping_list: true).in_shopping_list?
  end

  test "デモのデータソースは買い物リストに入っていない補充カードを返す" do
    assert(HomeDashboard::DemoSource.new.restock_items.none?(&:in_shopping_list?))
  end
end
