require "test_helper"

# 日本語ロケール（config/locales/ja.yml）
class JapaneseLocaleTest < ActiveSupport::TestCase
  def full_messages(record)
    record.valid?
    record.errors.full_messages
  end

  test "default locale is ja and en stays available" do
    assert_equal :ja, I18n.default_locale
    assert_equal %i[ja en], I18n.available_locales
    assert_equal :ja, I18n.locale
  end

  test "model names are Japanese" do
    {
      Item => "品目", Stock => "在庫", Location => "場所", Box => "箱", ShoppingListItem => "買い物リストの項目"
    }.each { |model, name| assert_equal name, model.model_name.human, model.name }
  end

  test "attribute names are Japanese" do
    {
      [Item, :name] => "品名", [Item, :category] => "カテゴリ", [Item, :unit] => "単位", [Item, :note] => "メモ",
      [Item, :low_stock_threshold] => "補充の目安",
      [Stock, :item] => "品目", [Stock, :location] => "場所", [Stock, :box] => "箱", [Stock, :quantity] => "量",
      [Stock, :expires_on] => "期限",
      [Location, :name] => "名前", [Location, :icon] => "アイコン",
      [Box, :name] => "名前", [Box, :location] => "場所",
      [ShoppingListItem, :item] => "品目", [ShoppingListItem, :name] => "品名", [ShoppingListItem, :quantity] => "数量",
      [ShoppingListItem, :purchased_at] => "購入日時"
    }.each { |(model, attr), label| assert_equal label, model.human_attribute_name(attr), "#{model}.#{attr}" }
  end

  test "stock validation messages are Japanese" do
    messages = full_messages(Stock.new(quantity: -1))

    assert_includes messages, "品目を入力してください"
    assert_includes messages, "量は0以上の値にしてください"
  end

  test "stock with a box in another location reads naturally" do
    stock = Stock.new(item: items(:milk), location: locations(:fridge), box: boxes(:closet_disaster_box), quantity: 1)

    assert_includes full_messages(stock), "箱は指定した場所に属していません"
  end

  test "item validation messages are Japanese" do
    assert_includes full_messages(Item.new(name: "")), "品名を入力してください"
    assert_includes full_messages(Item.new(name: items(:milk).name)), "品名はすでに存在します"
    assert_includes full_messages(Item.new(name: "x", low_stock_threshold: -1)), "補充の目安は0以上の値にしてください"
    assert_includes full_messages(Item.new(name: "x", low_stock_threshold: "abc")), "補充の目安は数値で入力してください"
    assert_includes full_messages(Item.new(name: "x", category: "unknown")), "カテゴリは一覧にありません"
  end

  test "location, box and shopping list messages are Japanese" do
    assert_includes full_messages(Location.new(name: "")), "名前を入力してください"
    assert_includes full_messages(Box.new(name: "箱")), "場所を入力してください"
    assert_includes full_messages(ShoppingListItem.new(name: "x", quantity: 0)), "数量は0より大きい値にしてください"
  end

  test "record_invalid message is Japanese" do
    error = assert_raises(ActiveRecord::RecordInvalid) { Location.create!(name: "") }

    assert_equal "バリデーションに失敗しました: 名前を入力してください", error.message
  end

  test "dates and times use slash formats" do
    assert_equal "2026/12/03", I18n.l(Date.new(2026, 12, 3))
    assert_equal "12/03", I18n.l(Date.new(2026, 12, 3), format: :short)
    assert_equal "2026/12/03 09:05", I18n.l(Time.zone.local(2026, 12, 3, 9, 5))
  end

  test "stock registration messages are not prefixed with attribute names" do
    registration = StockRegistration.new

    registration.valid?

    assert_equal ["名前を入力してください", "量を入力してください"], registration.errors.full_messages
  end

  def copied(record)
    record.valid?
    StockRegistration.new.tap { |registration| registration.send(:copy_errors, record) }.errors
  end

  test "stock errors copied into the registration read as full sentences on the form fields" do
    stock = Stock.new(item: items(:milk), location: locations(:fridge), box: boxes(:closet_disaster_box), quantity: 1)
    errors = copied(stock)

    assert_equal ["箱は指定した場所に属していません"], errors.messages_for(:box_name)
    assert_equal ["箱は指定した場所に属していません"], errors.full_messages_for(:box_name)
  end

  test "location and box errors copied into the registration use the form labels (TICKET-013)" do
    assert_equal ["場所を入力してください"], copied(Location.new(name: "")).messages_for(:location_name)
    assert_equal ["場所はすでに存在します"], copied(Location.new(name: locations(:fridge).name)).messages_for(:location_name)

    duplicate_box = Box.new(name: boxes(:closet_disaster_box).name, location: locations(:closet))
    assert_equal ["箱はすでに存在します"], copied(duplicate_box).messages_for(:box_name)
  end

  test "item errors copied into the registration use the form labels" do
    assert_equal ["名前はすでに存在します"], copied(Item.new(name: items(:milk).name)).messages_for(:name)
  end

  test "errors without a form field are copied to base as model full messages" do
    errors = copied(Stock.new(quantity: 1))

    assert_equal ["品目を入力してください"], errors.messages_for(:base)
    assert_equal ["品目を入力してください"], errors.full_messages_for(:base)
  end
end
