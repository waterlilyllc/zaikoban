require "test_helper"

# TICKET-010: POST /stocks/:stock_id/consumption（使う）・/replenishment（補充）
class Stocks::AdjustmentsTest < ActionDispatch::IntegrationTest
  ORIGIN = "http://www.example.com/stocks".freeze

  def assert_toast(type, text)
    follow_redirect!
    assert_select "[data-testid=toast][data-toast-type=#{type}] p", text:
  end

  # --- ルーティング ---

  test "consumption and replenishment are singular resources nested under stocks" do
    assert_routing({ method: "post", path: "/stocks/7/consumption" },
                   controller: "stocks/consumptions", action: "create", stock_id: "7")
    assert_routing({ method: "post", path: "/stocks/7/replenishment" },
                   controller: "stocks/replenishments", action: "create", stock_id: "7")
    assert_equal "/stocks/7/consumption", stock_consumption_path(7)
    assert_equal "/stocks/7/replenishment", stock_replenishment_path(7)
    %w[stocks/consumptions stocks/replenishments].each do |controller|
      actions = Rails.application.routes.routes.select { |r| r.defaults[:controller] == controller }.map { |r| r.defaults[:action] }
      assert_equal %w[create], actions, controller
    end
  end

  # --- 使う ---

  test "consume uses 1 and returns to the referer with a notice" do
    stock = stocks(:water_disaster_box)

    post stock_consumption_path(stock), headers: { "Referer" => ORIGIN }

    assert_response :see_other
    assert_redirected_to ORIGIN
    assert_equal 11, stock.reload.quantity
    assert_toast :notice, "保存水 2Lを1本使いました（残り 11本）"
  end

  test "consume suggests the shopping list when the item becomes low on stock" do
    stock = stocks(:milk_fridge_new) # 牛乳: 目安 1、合計 1 1/4 → 1/4

    post stock_consumption_path(stock), headers: { "Referer" => ORIGIN }

    assert_equal 0, stock.reload.quantity
    assert_toast :notice, "牛乳を1本使いました（残り 0本）。在庫が少なくなりました。買い物リストに追加できます"
  end

  test "consume accepts a fractional amount" do
    stock = stocks(:water_disaster_box)

    post stock_consumption_path(stock), params: { amount: "0.5" }, headers: { "Referer" => ORIGIN }

    assert_equal BigDecimal("11.5"), stock.reload.quantity
    assert_toast :notice, "保存水 2Lを1/2本使いました（残り 11 1/2本）"
  end

  test "the low-stock suggestion is not added while stock is sufficient" do
    Stock.create!(item: items(:milk), quantity: 5)
    stock = stocks(:milk_fridge_new)

    post stock_consumption_path(stock), params: { amount: "0.25" }, headers: { "Referer" => ORIGIN }

    assert_toast :notice, "牛乳を1/4本使いました（残り 3/4本）"
  end

  test "consume falls back to the item detail without a referer" do
    stock = stocks(:water_disaster_box)

    post stock_consumption_path(stock)

    assert_response :see_other
    assert_redirected_to item_path(stock.item)
  end

  test "an external referer is not followed" do
    stock = stocks(:water_disaster_box)

    post stock_consumption_path(stock), headers: { "Referer" => "https://evil.example.org/" }

    assert_redirected_to item_path(stock.item)
  end

  test "consuming an empty stock warns and changes nothing" do
    stock = Stock.create!(item: items(:milk), location: locations(:fridge), quantity: 0)

    post stock_consumption_path(stock), headers: { "Referer" => ORIGIN }

    assert_response :see_other
    assert_equal 0, stock.reload.quantity
    assert_toast :alert, "牛乳はもう残っていません"
  end

  test "an invalid amount warns and changes nothing" do
    stock = stocks(:water_disaster_box)

    post stock_consumption_path(stock), params: { amount: "-1" }, headers: { "Referer" => ORIGIN }

    assert_equal 12, stock.reload.quantity
    assert_toast :alert, "量は0より大きい数（小数第2位まで）で指定してください"
  end

  # --- 補充 ---

  test "replenish adds 1 and returns with a notice" do
    stock = stocks(:milk_fridge_opened)

    post stock_replenishment_path(stock), headers: { "Referer" => ORIGIN }

    assert_response :see_other
    assert_redirected_to ORIGIN
    assert_equal BigDecimal("1.25"), stock.reload.quantity
    assert_toast :notice, "牛乳を1本補充しました（残り 1 1/4本）"
  end

  test "replenishing beyond the limit warns" do
    stock = Stock.create!(item: items(:milk), quantity: BigDecimal("99999999.5"))

    post stock_replenishment_path(stock), headers: { "Referer" => ORIGIN }

    assert_equal BigDecimal("99999999.5"), stock.reload.quantity
    assert_toast :alert, "牛乳をこれ以上補充できません（量が大きすぎます）"
  end

  # --- 404 / CSRF ---

  test "missing stock responds 404 for both operations" do
    post stock_consumption_path(0)
    assert_response :not_found

    post stock_replenishment_path(0)
    assert_response :not_found
  end

  test "requests without a CSRF token are rejected" do
    ActionController::Base.allow_forgery_protection = true
    stock = stocks(:water_disaster_box)

    post stock_consumption_path(stock)
    assert_response :unprocessable_entity
    post stock_replenishment_path(stock)
    assert_response :unprocessable_entity
    assert_equal 12, stock.reload.quantity
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  test "GET is not routed" do
    get "/stocks/#{stocks(:water_disaster_box).id}/consumption"
    assert_response :not_found
  end

  # --- 一覧カードの「使った」 ---

  test "stock list cards post 使った to their own stock and return to the list" do
    stock = stocks(:water_disaster_box)
    get stocks_path

    assert_select "form[action=?] button[data-stock-action=use]", stock_consumption_path(stock), 1

    post stock_consumption_path(stock), headers: { "Referer" => "http://www.example.com/stocks" }
    assert_redirected_to "/stocks"
    assert_equal 11, stock.reload.quantity
  end
end
