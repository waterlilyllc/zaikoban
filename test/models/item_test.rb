require "test_helper"

class ItemTest < ActiveSupport::TestCase
  fixtures :all

  # --- 属性・バリデーション -------------------------------------------------

  test "名前とカテゴリがあれば有効" do
    item = Item.new(name: "トイレットペーパー", category: :daily, unit: "ロール", note: "12ロール入り")
    assert item.valid?
  end

  test "名前が空なら無効" do
    item = Item.new(name: "")
    assert_not item.valid?
    assert_includes item.errors.attribute_names, :name
  end

  test "名前が空白のみなら無効" do
    item = Item.new(name: " 　 ")
    assert_not item.valid?
    assert_includes item.errors.attribute_names, :name
  end

  test "名前の前後の空白を除去する" do
    assert_equal "牛乳 1L", Item.new(name: "　牛乳 1L  ").name
  end

  test "名前が重複すると無効（空白除去後に比較）" do
    item = Item.new(name: " #{items(:milk).name} ")
    assert_not item.valid?
    assert_includes item.errors.attribute_names, :name
  end

  test "カテゴリは 食品/日用品/飲料/防災/その他 の 5 種" do
    assert_equal %w[food daily drink disaster other], Item.categories.keys
    assert_equal %w[food daily drink disaster other], Item.categories.values
  end

  test "カテゴリの表示ラベルを持つ" do
    assert_equal({ food: "食品", daily: "日用品", drink: "飲料", disaster: "防災", other: "その他" },
                 Item::CATEGORY_LABELS)
  end

  test "カテゴリ未指定なら その他 になる" do
    assert_equal "other", Item.new(name: "なにか").category
    assert_equal "other", Item.create!(name: "なにか").reload.category
  end

  test "不正なカテゴリはバリデーションエラーになる" do
    item = Item.new(name: "なにか", category: "weapon")
    assert_not item.valid?
    assert_includes item.errors.attribute_names, :category
  end

  test "カテゴリが nil なら無効" do
    item = Item.new(name: "なにか", category: nil)
    assert_not item.valid?
    assert_includes item.errors.attribute_names, :category
  end

  test "在庫少なめしきい値は任意" do
    assert Item.new(name: "なにか", low_stock_threshold: nil).valid?
    assert Item.new(name: "なにか", low_stock_threshold: 0).valid?
    assert Item.new(name: "なにか", low_stock_threshold: 1.5).valid?
  end

  test "在庫少なめしきい値が負なら無効" do
    item = Item.new(name: "なにか", low_stock_threshold: -1)
    assert_not item.valid?
    assert_includes item.errors.attribute_names, :low_stock_threshold
  end

  # --- 集計・状態判定 -------------------------------------------------------

  test "total_quantity は在庫数量の合計（小数を含む）" do
    assert_equal BigDecimal("1.25"), items(:milk).total_quantity
  end

  test "total_quantity は在庫が無ければ 0" do
    assert_equal 0, items(:rice).total_quantity
    assert_equal 0, Item.new(name: "未保存").total_quantity
  end

  test "total_quantity は関連ロード済みでも同じ値を追加クエリ無しで返す" do
    item = Item.includes(:stocks).find(items(:milk).id)
    queries = count_queries { assert_equal BigDecimal("1.25"), item.total_quantity }
    assert_equal 0, queries
  end

  test "earliest_expires_on は最も近い期限を返す" do
    assert_equal Date.current + 2, items(:milk).earliest_expires_on
  end

  test "earliest_expires_on は期限付きの在庫が無ければ nil" do
    assert_nil items(:tissue).earliest_expires_on
    assert_nil items(:rice).earliest_expires_on
  end

  test "earliest_expires_on は関連ロード済みでも同じ値を返す" do
    item = Item.includes(:stocks).find(items(:milk).id)
    queries = count_queries { assert_equal Date.current + 2, item.earliest_expires_on }
    assert_equal 0, queries
  end

  test "low_stock? はしきい値が設定されていれば合計量がしきい値以下で true" do
    milk = items(:milk) # 合計 1.25, しきい値 1
    assert_not milk.low_stock?
    milk.low_stock_threshold = 1.25
    assert milk.low_stock?
  end

  test "low_stock? はしきい値未設定なら合計量 0 のときだけ true" do
    assert items(:rice).low_stock?        # 在庫なし
    assert_not items(:tissue).low_stock?  # 在庫 3
  end

  test "low_stock? はしきい値 6 に対し 12 本なら false" do
    assert_not items(:water).low_stock?
  end

  private

  def count_queries(&block)
    count = 0
    counter = ->(*, payload) { count += 1 unless payload[:name].in?(%w[SCHEMA TRANSACTION]) }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
    count
  end
end
