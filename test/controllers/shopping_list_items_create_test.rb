require "test_helper"
require "minitest/mock"

# TICKET-017: 他画面から買い物リストへの追加 POST /shopping_list
class ShoppingListItemsCreateTest < ActionDispatch::IntegrationTest
  fixtures :all

  # 操作元（トーストを描画できる実在の画面）
  ORIGIN = "http://www.example.com/stocks".freeze

  def assert_back_to(location)
    assert_response :see_other
    assert_redirected_to location
  end

  def assert_toast(type, text)
    follow_redirect!
    assert_select "[data-testid=toast][data-toast-type=#{type}] p", text: text
  end

  # --- ルーティング ---------------------------------------------------------

  test "POST /shopping_list は shopping_list_items#create に解決し、一覧と購入状態のルートを維持する" do
    assert_routing({ method: "post", path: "/shopping_list" }, controller: "shopping_list_items", action: "create")
    assert_routing "/shopping_list", controller: "shopping_list_items", action: "index"
    assert_routing({ method: "delete", path: "/shopping_list/1/purchase" },
                   controller: "shopping_list_items/purchases", action: "destroy", shopping_list_item_id: "1")
    actions = Rails.application.routes.routes
      .select { |r| r.defaults[:controller] == "shopping_list_items" }
      .map { |r| r.defaults[:action] }
    assert_equal %w[create index], actions.sort
  end

  # --- 追加 -----------------------------------------------------------------

  test "品目を指定すると、品名を補完した未購入項目を作成し、操作元へ通知付きで戻す" do
    item = items(:rice)

    assert_difference -> { ShoppingListItem.unpurchased.where(item:).count }, 1 do
      post shopping_list_items_path, params: { item_id: item.id }, headers: { "Referer" => ORIGIN }
    end

    entry = ShoppingListItem.unpurchased.find_by!(item:)
    assert_equal item.name, entry.name
    assert_nil entry.quantity
    assert_back_to ORIGIN
    assert_toast :notice, "#{item.name}を買い物リストに追加しました"
  end

  test "数量を指定するとその数量で作成する" do
    post shopping_list_items_path, params: { item_id: items(:rice).id, quantity: "2.5" }

    assert_equal BigDecimal("2.5"), ShoppingListItem.unpurchased.find_by!(item: items(:rice)).quantity
  end

  test "操作元が分からなければ買い物リスト画面へ戻す" do
    post shopping_list_items_path, params: { item_id: items(:rice).id }

    assert_back_to shopping_list_items_path
  end

  test "別ホストの操作元へは戻さず買い物リスト画面へ戻す" do
    post shopping_list_items_path, params: { item_id: items(:rice).id }, headers: { "Referer" => "https://evil.example.org/" }

    assert_back_to shopping_list_items_path
  end

  test "追加しても在庫は作成・変更しない" do
    stocks_before = Stock.order(:id).pluck(:id, :quantity)

    post shopping_list_items_path, params: { item_id: items(:rice).id }

    assert_equal stocks_before, Stock.order(:id).pluck(:id, :quantity)
  end

  # --- 重複の防止 -----------------------------------------------------------

  test "未購入が既にある品目は重複させず「すでにある」と通知する" do
    assert_no_difference "ShoppingListItem.count" do
      post shopping_list_items_path, params: { item_id: items(:milk).id }, headers: { "Referer" => ORIGIN }
    end

    assert_back_to ORIGIN
    assert_toast :notice, "牛乳はすでに買い物リストにあります"
  end

  test "競合で DB の一意制約に違反しても 500 にせず「すでにある」と通知する" do
    raise_not_unique = ->(*) { raise ActiveRecord::RecordNotUnique, "duplicate key" }

    ShoppingListItem.stub(:create!, raise_not_unique) do
      assert_no_difference "ShoppingListItem.count" do
        post shopping_list_items_path, params: { item_id: items(:rice).id }
      end
    end

    assert_back_to shopping_list_items_path
    assert_toast :notice, "#{items(:rice).name}はすでに買い物リストにあります"
  end

  test "購入済みの項目しか無い品目は新しい未購入項目を作成する" do
    item = items(:tissue)

    assert_difference -> { ShoppingListItem.unpurchased.where(item:).count }, 1 do
      post shopping_list_items_path, params: { item_id: item.id }
    end
    assert_toast :notice, "#{item.name}を買い物リストに追加しました"
  end

  # --- 異常系 ---------------------------------------------------------------

  test "存在しない品目は 404 で項目を作成しない" do
    assert_no_difference "ShoppingListItem.count" do
      post shopping_list_items_path, params: { item_id: Item.maximum(:id).to_i + 1 }
    end
    assert_response :not_found
  end

  test "品目の指定が無ければ 400 で項目を作成しない" do
    assert_no_difference "ShoppingListItem.count" do
      post shopping_list_items_path, params: { quantity: 1 }
    end
    assert_response :bad_request
  end

  test "数量が不正なら作成せず警告トーストで戻す" do
    %w[0 -1 abc].each do |quantity|
      assert_no_difference "ShoppingListItem.count", quantity do
        post shopping_list_items_path, params: { item_id: items(:rice).id, quantity: }, headers: { "Referer" => ORIGIN }
      end
      assert_back_to ORIGIN
      assert_toast :alert, "#{items(:rice).name}を買い物リストに追加できませんでした（数量を確認してください）"
    end
  end

  test "CSRF トークンの無い追加は拒否し、項目を作成しない" do
    ActionController::Base.allow_forgery_protection = true

    assert_no_difference "ShoppingListItem.count" do
      post shopping_list_items_path, params: { item_id: items(:rice).id }
    end
    assert_response :unprocessable_entity
  ensure
    ActionController::Base.allow_forgery_protection = false
  end
end
