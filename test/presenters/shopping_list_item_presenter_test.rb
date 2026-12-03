require "test_helper"

class ShoppingListItemPresenterTest < ActiveSupport::TestCase
  def build_item(name: "牛乳", unit: "本", threshold: 1, quantities: [0.25])
    item = Item.new(name:, unit:, low_stock_threshold: threshold)
    quantities.each { |q| item.stocks.build(quantity: q) }
    item.association(:stocks).loaded! # コントローラの includes(item: :stocks) 済みの状態を再現する
    item
  end

  def present(**attrs)
    ShoppingListItemPresenter.new(ShoppingListItem.new(id: 7, name: "牛乳", **attrs))
  end

  test "id と品名を返す" do
    presenter = present
    assert_equal 7, presenter.id
    assert_equal "牛乳", presenter.name
  end

  test "未購入の状態" do
    presenter = present
    assert_not presenter.purchased?
    assert_equal "牛乳 購入済み", presenter.toggle_label
    assert_nil presenter.purchased_at_label
  end

  test "購入済みの状態と購入日時（日本時間）" do
    presenter = present(purchased_at: Time.utc(2026, 12, 2, 9, 0))
    assert presenter.purchased?
    assert_equal "牛乳 購入済み", presenter.toggle_label, "トグル名は状態に依らず一定"
    assert_equal "12/2 18:00 購入", presenter.purchased_at_label
  end

  test "数量は紐づく Item の単位付きで分数表記する" do
    assert_equal "2本", present(item: build_item, quantity: 2).quantity_label
    assert_equal "1/2本", present(item: build_item, quantity: 0.5).quantity_label
  end

  test "未紐づけの数量は単位なし、数量未設定なら nil" do
    assert_equal "3", present(quantity: 3).quantity_label
    assert_nil present(quantity: nil).quantity_label
  end

  test "紐づく Item の在庫合計を単位付きで返す" do
    presenter = present(item: build_item(quantities: [0.25, 1]))
    assert presenter.linked?
    assert_equal "在庫 1 1/4本", presenter.stock_label
  end

  test "未紐づけなら在庫情報は nil で少なめではない" do
    presenter = present
    assert_not presenter.linked?
    assert_nil presenter.stock_label
    assert_not presenter.low_stock?
  end

  test "紐づく Item の在庫少なめを返す" do
    assert present(item: build_item(threshold: 1, quantities: [0.25])).low_stock?
    assert_not present(item: build_item(threshold: 1, quantities: [5])).low_stock?
  end

  test "値の算出で DB に問い合わせない" do
    presenter = present(item: build_item, quantity: 2, purchased_at: Time.current)
    queries = []
    callback = ->(*, payload) { queries << payload[:sql] unless payload[:name].in?(%w[SCHEMA TRANSACTION]) }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
      %i[id name purchased? toggle_label quantity_label linked? stock_label low_stock? purchased_at_label]
        .each { |m| presenter.public_send(m) }
    end
    assert_empty queries
  end
end
