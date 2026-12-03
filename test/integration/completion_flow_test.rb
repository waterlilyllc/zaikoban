require "test_helper"

# TICKET-014: 状態を変える操作のあとの遷移規則（design.md「遷移規則」の表）
#
# 全操作が 303 で決まった画面へ戻り、結果をトーストで伝えることを 1 か所で確かめる。
class CompletionFlowTest < ActionDispatch::IntegrationTest
  ORIGIN = "http://www.example.com/stocks?filter=expiring".freeze

  def assert_toast(type)
    follow_redirect!
    assert_response :success
    assert_select "[data-testid=toast][data-toast-type=?]", type.to_s
  end

  test "在庫の追加: 品目の詳細へ 303 で遷移し、notice を出す" do
    post stocks_path, params: { stock: { name: "サバ缶", quantity: "2" } }

    assert_response :see_other
    assert_redirected_to item_path(Item.find_by!(name: "サバ缶"))
    assert_toast :notice
  end

  test "在庫の追加（入力不正）: リダイレクトせず 422 でフォームを再表示する" do
    post stocks_path, params: { stock: { name: "", quantity: "2" } }

    assert_response :unprocessable_entity
    assert_select "form[action=?]", stocks_path
  end

  {
    "使う" => :stock_consumption_path,
    "補充" => :stock_replenishment_path
  }.each do |label, route|
    test "#{label}: 操作元へ 303 で戻り、notice を出す" do
      post public_send(route, stocks(:milk_fridge_new)), headers: { "HTTP_REFERER" => ORIGIN }

      assert_response :see_other
      assert_redirected_to ORIGIN
      assert_toast :notice
    end

    test "#{label}: 操作元が他のホストなら品目の詳細へ 303 で戻る" do
      post public_send(route, stocks(:milk_fridge_new)), headers: { "HTTP_REFERER" => "https://evil.example/stocks" }

      assert_response :see_other
      assert_redirected_to item_path(items(:milk))
    end
  end

  test "買い物リストへの追加: 操作元へ 303 で戻り、notice を出す" do
    post shopping_list_items_path, params: { item_id: items(:rice).id }, headers: { "HTTP_REFERER" => ORIGIN }

    assert_response :see_other
    assert_redirected_to ORIGIN
    assert_toast :notice
  end

  test "買い物リストへの追加: 操作元が他のホストなら買い物リストへ 303 で戻る" do
    post shopping_list_items_path, params: { item_id: items(:rice).id }, headers: { "HTTP_REFERER" => "https://evil.example/" }

    assert_response :see_other
    assert_redirected_to shopping_list_items_path
  end

  test "購入済みにする・未購入に戻す: 買い物リストの該当項目へ 303 で戻り、notice を出す" do
    entry = shopping_list_items(:milk_to_buy)
    anchor = shopping_list_items_path(anchor: "shopping_list_item_#{entry.id}")

    post shopping_list_item_purchase_path(entry)
    assert_response :see_other
    assert_redirected_to anchor
    assert_toast :notice

    delete shopping_list_item_purchase_path(entry)
    assert_response :see_other
    assert_redirected_to anchor
    assert_toast :notice
  end
end
