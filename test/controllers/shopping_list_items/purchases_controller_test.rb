require "test_helper"
require "minitest/mock"

class ShoppingListItems::PurchasesControllerTest < ActionDispatch::IntegrationTest
  fixtures :all

  # --- ルーティング ---------------------------------------------------------

  test "POST /shopping_list/:id/purchase は購入済みにする操作に解決する" do
    assert_routing({ method: "post", path: "/shopping_list/1/purchase" },
                   controller: "shopping_list_items/purchases", action: "create", shopping_list_item_id: "1")
    assert_equal "/shopping_list/1/purchase", shopping_list_item_purchase_path(1)
  end

  test "DELETE /shopping_list/:id/purchase は未購入に戻す操作に解決する" do
    assert_routing({ method: "delete", path: "/shopping_list/1/purchase" },
                   controller: "shopping_list_items/purchases", action: "destroy", shopping_list_item_id: "1")
  end

  test "状態変更は GET では受け付けない" do
    get "/shopping_list/1/purchase"
    assert_response :not_found
    verbs = Rails.application.routes.routes
      .select { |r| r.defaults[:controller] == "shopping_list_items/purchases" }
      .map(&:verb)
    assert_equal %w[DELETE POST], verbs.sort
  end

  test "買い物リスト一覧のルートを維持する" do
    assert_routing "/shopping_list", controller: "shopping_list_items", action: "index"
  end

  # --- 購入済みにする -------------------------------------------------------

  def assert_redirected_to_entry(entry)
    assert_response :see_other
    assert_redirected_to shopping_list_items_path(anchor: "shopping_list_item_#{entry.id}")
  end

  def assert_toast(type, text)
    follow_redirect!
    assert_response :success
    assert_select "[data-testid=toast][data-toast-type=#{type}] p", text: text
  end

  test "未購入項目を購入済みにし、通知付きで一覧の該当項目へ戻す" do
    entry = shopping_list_items(:milk_to_buy)

    freeze_time do
      post shopping_list_item_purchase_path(entry)
      assert_equal Time.current, entry.reload.purchased_at
    end

    assert_redirected_to_entry(entry)
    assert_toast :notice, "牛乳を購入済みにしました"
  end

  test "購入済みにしても在庫は作成・変更しない" do
    entry = shopping_list_items(:milk_to_buy)
    stocks_before = Stock.order(:id).pluck(:id, :quantity)

    assert_no_difference "Stock.count" do
      post shopping_list_item_purchase_path(entry)
    end
    assert_equal stocks_before, Stock.order(:id).pluck(:id, :quantity)
  end

  test "購入済み項目への再送信では購入日時を変えず、エラーにしない" do
    entry = shopping_list_items(:tissue_bought)
    purchased_at = entry.purchased_at

    post shopping_list_item_purchase_path(entry)

    assert_equal purchased_at, entry.reload.purchased_at
    assert_redirected_to_entry(entry)
    assert_toast :notice, "#{entry.name}を購入済みにしました"
  end

  # --- 未購入に戻す ---------------------------------------------------------

  test "購入済み項目を未購入に戻し、通知付きで一覧の該当項目へ戻す" do
    entry = shopping_list_items(:tissue_bought)

    delete shopping_list_item_purchase_path(entry)

    assert_not entry.reload.purchased?
    assert_redirected_to_entry(entry)
    assert_toast :notice, "#{entry.name}を未購入に戻しました"
  end

  test "未購入項目への戻しの再送信では状態を変えず、エラーにしない" do
    entry = shopping_list_items(:milk_to_buy)

    delete shopping_list_item_purchase_path(entry)

    assert_not entry.reload.purchased?
    assert_redirected_to_entry(entry)
    assert_toast :notice, "牛乳を未購入に戻しました"
  end

  test "同じ品目の未購入が既にあるときは購入済みのまま、警告トーストで戻す" do
    unpurchased = shopping_list_items(:milk_to_buy)
    bought = ShoppingListItem.create!(item: unpurchased.item, purchased_at: 1.day.ago)
    purchased_at = bought.purchased_at

    delete shopping_list_item_purchase_path(bought)

    assert_equal purchased_at, bought.reload.purchased_at
    assert_redirected_to_entry(bought)
    assert_toast :alert, "牛乳は未購入リストにすでにあるため、未購入に戻せませんでした"
  end

  test "競合で DB の一意制約に違反しても 500 にせず、警告トーストで戻す" do
    bought = shopping_list_items(:tissue_bought)
    # モデルの検証を通過した後に DB の部分一意インデックスで弾かれる競合を再現する
    racing = ShoppingListItem.find(bought.id)
    racing.define_singleton_method(:mark_unpurchased!) { raise ActiveRecord::RecordNotUnique, "duplicate key" }

    ShoppingListItem.stub(:find, racing) do
      delete shopping_list_item_purchase_path(bought)
    end

    assert bought.reload.purchased?
    assert_redirected_to_entry(bought)
    assert_toast :alert, "#{bought.name}は未購入リストにすでにあるため、未購入に戻せませんでした"
  end

  # --- 異常系 ---------------------------------------------------------------

  test "存在しない項目は 404 で、どの項目も変更しない" do
    missing_id = ShoppingListItem.maximum(:id).to_i + 1
    before = ShoppingListItem.order(:id).pluck(:id, :purchased_at)

    post shopping_list_item_purchase_path(missing_id)
    assert_response :not_found
    delete shopping_list_item_purchase_path(missing_id)
    assert_response :not_found

    assert_equal before, ShoppingListItem.order(:id).pluck(:id, :purchased_at)
  end

  test "CSRF トークンの無い送信は拒否し、項目を変更しない" do
    entry = shopping_list_items(:milk_to_buy)
    ActionController::Base.allow_forgery_protection = true

    post shopping_list_item_purchase_path(entry)

    assert_response :unprocessable_entity
    assert_not entry.reload.purchased?
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  test "一覧のチェックフォームをそのまま送信して購入済みにできる（CSRF 有効・JS なし）" do
    entry = shopping_list_items(:milk_to_buy)
    ActionController::Base.allow_forgery_protection = true

    get shopping_list_items_path
    form = css_select("#shopping_list_item_#{entry.id} form").sole
    params = form.css("input[type=hidden]").to_h { |input| [input["name"], input["value"]] }
    assert params["authenticity_token"].present?, "フォームに CSRF トークンが無い"

    post form["action"], params: params

    assert entry.reload.purchased?
    assert_redirected_to_entry(entry)
  ensure
    ActionController::Base.allow_forgery_protection = false
  end
end
