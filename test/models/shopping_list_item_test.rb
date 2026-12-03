require "test_helper"

class ShoppingListItemTest < ActiveSupport::TestCase
  fixtures :all

  # --- 属性・バリデーション -------------------------------------------------

  test "名前だけでも有効（アイテム紐づけ・数量は任意）" do
    assert ShoppingListItem.new(name: "単三電池").valid?
  end

  test "名前が空でアイテムも無ければ無効" do
    entry = ShoppingListItem.new(name: " ")
    assert_not entry.valid?
    assert_includes entry.errors.attribute_names, :name
  end

  test "名前の前後の空白を除去する" do
    assert_equal "単三電池", ShoppingListItem.new(name: "　単三電池 ").name
  end

  test "アイテムに紐づけて名前未指定ならアイテム名を補完する" do
    entry = ShoppingListItem.create!(item: items(:rice))
    assert_equal "お米", entry.name
  end

  test "名前を指定した場合はアイテム名で上書きしない" do
    entry = ShoppingListItem.create!(item: items(:rice), name: "無洗米 5kg")
    assert_equal "無洗米 5kg", entry.name
  end

  test "数量は任意で 0 より大きい値のみ有効" do
    assert ShoppingListItem.new(name: "x", quantity: nil).valid?
    assert ShoppingListItem.new(name: "x", quantity: 0.5).valid?
    [0, -1].each do |q|
      entry = ShoppingListItem.new(name: "x", quantity: q)
      assert_not entry.valid?, "quantity=#{q} は無効であるべき"
      assert_includes entry.errors.attribute_names, :quantity
    end
  end

  # --- 購入状態 -------------------------------------------------------------

  test "作成直後は未購入" do
    entry = ShoppingListItem.create!(name: "単三電池")
    assert_not entry.purchased?
    assert_nil entry.purchased_at
  end

  test "mark_purchased! で購入日時を記録する" do
    entry = shopping_list_items(:milk_to_buy)
    at = Time.zone.local(2027, 1, 2, 10, 0, 0)
    entry.mark_purchased!(at: at)
    assert entry.reload.purchased?
    assert_equal at, entry.purchased_at
  end

  test "mark_purchased! は省略時に現在時刻を記録する" do
    entry = shopping_list_items(:milk_to_buy)
    freeze_time do
      entry.mark_purchased!
      assert_equal Time.current, entry.reload.purchased_at
    end
  end

  test "mark_unpurchased! で購入日時を消去する" do
    entry = shopping_list_items(:tissue_bought)
    entry.mark_unpurchased!
    assert_not entry.reload.purchased?
    assert_nil entry.purchased_at
  end

  test "unpurchased / purchased スコープで区別して取得できる" do
    assert_includes ShoppingListItem.unpurchased, shopping_list_items(:milk_to_buy)
    assert_not_includes ShoppingListItem.unpurchased, shopping_list_items(:tissue_bought)
    assert_includes ShoppingListItem.purchased, shopping_list_items(:tissue_bought)
    assert_not_includes ShoppingListItem.purchased, shopping_list_items(:milk_to_buy)
  end

  test "purchased は購入日時の新しい順" do
    older = ShoppingListItem.create!(name: "古い", purchased_at: 3.days.ago)
    newer = ShoppingListItem.create!(name: "新しい", purchased_at: 1.hour.ago)
    list = ShoppingListItem.purchased.to_a
    assert_operator list.index(newer), :<, list.index(older)
  end

  # --- 重複防止 -------------------------------------------------------------

  test "同じアイテムの未購入項目は重複登録できない" do
    entry = ShoppingListItem.new(item: items(:milk))
    assert_not entry.valid?
    assert_includes entry.errors.attribute_names, :item_id
  end

  test "購入済みしか無いアイテムは再登録できる" do
    assert ShoppingListItem.new(item: items(:tissue)).valid?
  end

  test "購入済みの項目は同じアイテムの未購入項目があっても有効" do
    assert ShoppingListItem.new(item: items(:milk), purchased_at: Time.current).valid?
  end

  test "未購入に戻すと重複する場合は RecordInvalid" do
    ShoppingListItem.create!(item: items(:tissue))
    assert_raises(ActiveRecord::RecordInvalid) do
      shopping_list_items(:tissue_bought).mark_unpurchased!
    end
  end

  test "アイテムに紐づかない項目同士は同名でも登録できる" do
    ShoppingListItem.create!(name: "単三電池")
    assert ShoppingListItem.new(name: "単三電池").valid?
  end

  # --- 関連・削除時挙動 -----------------------------------------------------

  test "アイテムは買い物リスト項目を持つ" do
    assert_includes items(:milk).shopping_list_items, shopping_list_items(:milk_to_buy)
  end

  test "アイテムを削除すると名前を残して紐づけを解除する" do
    entry = shopping_list_items(:milk_to_buy)
    assert_no_difference "ShoppingListItem.count" do
      items(:milk).destroy!
    end
    entry.reload
    assert_nil entry.item_id
    assert_equal "牛乳", entry.name
  end

  # --- unpurchased_item_ids（TICKET-017） ---

  def queries_during(&)
    queries = []
    callback = ->(*, payload) { queries << payload[:sql] unless %w[SCHEMA TRANSACTION].include?(payload[:name]) }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record", &)
    queries
  end

  test "未購入の項目を持つ品目の id を 1 クエリで返し、購入済みのみの品目と nil は除く" do
    ids = [items(:milk).id, items(:tissue).id, items(:rice).id, nil]
    result = nil

    queries = queries_during { result = ShoppingListItem.unpurchased_item_ids(ids) }

    assert_equal Set[items(:milk).id], result
    assert_equal 1, queries.size
  end

  test "空の入力では問い合わせずに空集合を返す" do
    result = nil
    queries = queries_during { result = ShoppingListItem.unpurchased_item_ids([nil]) }

    assert_equal Set.new, result
    assert_empty queries
  end
end
