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
end
