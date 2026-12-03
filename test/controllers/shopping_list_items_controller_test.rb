require "test_helper"

class ShoppingListItemsControllerTest < ActionDispatch::IntegrationTest
  # --- ルーティング ---------------------------------------------------------

  test "/shopping_list は shopping_list_items#index に解決する" do
    assert_routing "/shopping_list", controller: "shopping_list_items", action: "index"
    assert_equal "/shopping_list", shopping_list_items_path
  end

  test "買い物リストは一覧のみをルーティングする" do
    actions = Rails.application.routes.routes
      .select { |r| r.defaults[:controller] == "shopping_list_items" }
      .map { |r| r.defaults[:action] }
    assert_equal ["index"], actions.uniq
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
end
