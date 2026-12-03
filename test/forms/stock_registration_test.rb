require "test_helper"

class StockRegistrationTest < ActiveSupport::TestCase
  fixtures :all

  def build(**overrides)
    StockRegistration.new({ name: "缶詰", quantity: "3", unit: "個", expires_on: "", location_name: "", box_name: "" }.merge(overrides))
  end

  def errors_for(registration, attr)
    registration.validate
    registration.errors.messages_for(attr)
  end

  # --- model_name ---

  test "is treated as a stock form (params[:stock], POST /stocks)" do
    assert_equal "stock", StockRegistration.model_name.param_key
    assert_equal "stocks", StockRegistration.model_name.route_key
    assert_not build.persisted?
  end

  test "a blank registration is invalid with Japanese messages" do
    registration = StockRegistration.new
    assert_not registration.valid?
    assert_equal ["名前を入力してください"], registration.errors.messages_for(:name)
    assert_equal ["量を入力してください"], registration.errors.messages_for(:quantity)
  end

  # --- 1.1 検証 ---

  test "name is normalized by removing surrounding spaces including full-width" do
    assert_equal "缶詰", build(name: "　 缶詰 　").normalized_name
  end

  test "name made of spaces only is blank" do
    assert_equal ["名前を入力してください"], errors_for(build(name: "　 　"), :name)
  end

  test "name length boundary is 100 characters" do
    assert_empty errors_for(build(name: "あ" * 100), :name)
    assert_equal ["名前は100文字以内で入力してください"], errors_for(build(name: "あ" * 101), :name)
  end

  {
    "0" => nil,
    "0.25" => nil,
    "1.5" => nil,
    "99999999.99" => nil,
    " 2 " => nil,
    "" => "量を入力してください",
    "abc" => "量は数字で入力してください",
    "1/2" => "量は数字で入力してください",
    "-0.01" => "量は0以上で入力してください",
    "100000000" => "量が大きすぎます",
    "1.005" => "量は小数第2位までで入力してください",
    # TICKET-013: 全角は半角に正規化する
    "１２" => nil,
    "２．５" => nil,
    "　３　" => nil,
    "－１" => "量は0以上で入力してください",
    "１／２" => "量は数字で入力してください"
  }.each do |input, message|
    test "quantity #{input.inspect} is #{message || "valid"}" do
      errors = errors_for(build(quantity: input), :quantity)
      message ? assert_equal([message], errors) : assert_empty(errors)
    end
  end

  test "quantity_value converts to BigDecimal" do
    assert_equal BigDecimal("1.5"), build(quantity: " 1.5 ").quantity_value
    assert_nil build(quantity: "abc").quantity_value
    assert_equal BigDecimal("2.5"), build(quantity: "２．５").quantity_value
  end

  test "unit length boundary is 10 characters and unit is optional" do
    assert_empty errors_for(build(unit: ""), :unit)
    assert_empty errors_for(build(unit: "あ" * 10), :unit)
    assert_equal ["単位は10文字以内で入力してください"], errors_for(build(unit: "あ" * 11), :unit)
  end

  test "expires_on is optional and must be a real date" do
    assert_empty errors_for(build(expires_on: ""), :expires_on)
    assert_empty errors_for(build(expires_on: "2026-12-31"), :expires_on)
    assert_equal Date.new(2026, 12, 31), build(expires_on: "2026-12-31").expires_on_value
    assert_nil build(expires_on: "").expires_on_value
    %w[2026-02-30 明日 2026/13/01].each do |bad|
      assert_equal ["期限は正しい日付で入力してください"], errors_for(build(expires_on: bad), :expires_on), bad
    end
  end

  test "past expiry dates are accepted" do
    assert_empty errors_for(build(expires_on: "2000-01-01"), :expires_on)
  end

  # --- TICKET-013: 場所・箱の名前 ---

  test "location and box names are limited to 50 characters" do
    assert_empty errors_for(build(location_name: "あ" * 50), :location_name)
    assert_equal ["場所は50文字以内で入力してください"], errors_for(build(location_name: "あ" * 51), :location_name)
    assert_empty errors_for(build(location_name: "物置", box_name: "い" * 50), :box_name)
    assert_equal ["箱は50文字以内で入力してください"], errors_for(build(location_name: "物置", box_name: "い" * 51), :box_name)
  end

  test "a box name alone is valid when exactly one box has that name" do
    assert build(box_name: " 防災ボックス ").valid?
  end

  test "a box name alone that does not exist asks for a location" do
    assert_equal ["新しい箱を作るときは場所も入力してください"], errors_for(build(box_name: "新しい箱"), :box_name)
  end

  test "a box name alone shared by several locations asks for a location" do
    Box.create!(name: "防災ボックス", location: locations(:fridge))
    assert_equal ["同じ名前の箱が複数の場所にあります。場所も入力してください"], errors_for(build(box_name: "防災ボックス"), :box_name)
  end

  test "any box name is valid together with a location name" do
    assert build(location_name: "冷蔵庫", box_name: "防災ボックス").valid?
    assert build(location_name: "新しい物置", box_name: "新しい箱").valid?
  end

  # --- 1.2 登録 ---

  test "save creates a new item with the unit and a stock" do
    registration = build(name: " 缶詰 ", quantity: "2.5", unit: "缶", expires_on: "2027-01-10",
                         location_name: "パントリー")

    assert_difference -> { Item.count } => 1, -> { Stock.count } => 1 do
      assert registration.save
    end
    item = registration.item
    assert_equal "缶詰", item.name
    assert_equal "缶", item.unit
    stock = registration.stock
    assert_equal item, stock.item
    assert_equal BigDecimal("2.5"), stock.quantity
    assert_equal Date.new(2027, 1, 10), stock.expires_on
    assert_equal locations(:pantry), stock.location
    assert_nil stock.box
    assert stock.persisted?
  end

  test "save reuses the existing item found by normalized name" do
    registration = build(name: "　牛乳 ", quantity: "1", unit: "パック")

    assert_difference -> { Item.count } => 0, -> { Stock.count } => 1 do
      assert registration.save
    end
    assert_equal items(:milk), registration.item
    assert_equal "本", items(:milk).reload.unit, "existing unit must not be overwritten"
    assert_equal "drink", items(:milk).category
  end

  test "save fills the unit of an existing item without one" do
    items(:milk).update!(unit: nil)
    assert build(name: "牛乳", unit: "本").save
    assert_equal "本", items(:milk).reload.unit
  end

  test "blank unit is stored as nil for a new item" do
    registration = build(unit: "  ")
    assert registration.save
    assert_nil registration.item.unit
  end

  test "existing location is reused by normalized name" do
    registration = build(location_name: "　冷蔵庫 ")
    assert_no_difference -> { Location.count } do
      assert registration.save
    end
    assert_equal locations(:fridge), registration.stock.location
    assert_not registration.created_location?
    assert_nil registration.stock.box
  end

  test "unknown location name creates a location" do
    registration = build(location_name: " 物置 ")
    assert_difference -> { Location.count } => 1 do
      assert registration.save
    end
    assert_equal "物置", registration.stock.location.name
    assert registration.created_location?
    assert_not registration.created_box?
  end

  test "existing box in the location is reused" do
    registration = build(location_name: "パントリー", box_name: "食品ストック箱")
    assert_no_difference %w[Location.count Box.count] do
      assert registration.save
    end
    assert_equal boxes(:pantry_food_box), registration.stock.box
    assert_equal locations(:pantry), registration.stock.location
  end

  test "box is looked up inside the given location and created there if missing" do
    # 防災ボックスは押し入れにあるが、冷蔵庫には無い → 冷蔵庫に新しく作る
    registration = build(location_name: "冷蔵庫", box_name: "防災ボックス")
    assert_difference -> { Box.count } => 1 do
      assert registration.save
    end
    box = registration.stock.box
    assert_equal locations(:fridge), box.location
    assert_equal "防災ボックス", box.name
    assert registration.created_box?
  end

  test "new location and new box are both created" do
    registration = build(location_name: "物置", box_name: "工具箱")
    assert_difference -> { Location.count } => 1, -> { Box.count } => 1 do
      assert registration.save
    end
    assert_equal "物置", registration.stock.box.location.name
    assert_equal registration.stock.location, registration.stock.box.location
  end

  test "box name alone uses that box and its location" do
    registration = build(box_name: "防災ボックス")
    assert registration.save
    assert_equal locations(:closet), registration.stock.location
    assert_equal boxes(:closet_disaster_box), registration.stock.box
  end

  test "created_summary describes newly created places" do
    assert_nil build.tap(&:save).created_summary
    assert_nil build(location_name: "冷蔵庫").tap(&:save).created_summary
    assert_equal "新しい場所「物置」を追加", build(location_name: "物置").tap(&:save).created_summary
    assert_equal "新しい箱「卵ケース」を追加", build(name: "卵", location_name: "冷蔵庫", box_name: "卵ケース").tap(&:save).created_summary
    assert_equal "新しい場所「納屋」・箱「棚A」を追加", build(name: "釘", location_name: "納屋", box_name: "棚A").tap(&:save).created_summary
  end

  test "save returns false and writes nothing when invalid" do
    registration = build(quantity: "-1")
    assert_no_difference -> { Item.count } do
      assert_not registration.save
    end
    assert_nil registration.stock
  end

  test "a failing stock rolls back the newly created item" do
    # モデル側の検証で Stock の作成だけが失敗する状況を作る（フォームの検証は通る）
    failing = Class.new(StockRegistration) do
      private

      def stock_attributes = super.merge(quantity: -1)
    end
    registration = failing.new(name: "ロールバック品", quantity: "1", location_name: "新しい物置", box_name: "新しい箱")

    assert_no_difference %w[Item.count Stock.count Location.count Box.count] do
      assert_not registration.save
    end
    assert_predicate registration.errors[:quantity], :any?
    assert_nil Item.find_by(name: "ロールバック品")
    assert_nil registration.stock
    assert_nil Location.find_by(name: "新しい物置")
  end

  test "a concurrent insert of the same name falls back to the existing item" do
    registration = build(name: "競合品")
    existing = nil
    original = Item.method(:create!)
    Item.define_singleton_method(:create!) do |*args, **kwargs|
      existing = original.call(name: "競合品")
      raise ActiveRecord::RecordNotUnique, "duplicate key"
    end

    assert registration.save
    assert_equal existing, registration.item
    assert_equal 1, Item.where(name: "競合品").count
  ensure
    Item.singleton_class.send(:remove_method, :create!)
  end

  test "a concurrent insert of the same location falls back to the existing one" do
    existing = nil
    original = Location.method(:create!)
    Location.define_singleton_method(:create!) do |*args, **kwargs|
      existing = original.call(name: "競合の物置")
      raise ActiveRecord::RecordNotUnique, "duplicate key"
    end

    registration = build(location_name: "競合の物置")
    assert registration.save
    assert_equal existing, registration.stock.location
    assert_not registration.created_location?
  ensure
    Location.singleton_class.send(:remove_method, :create!)
  end

  test "a concurrent insert of the same box falls back to the existing one" do
    existing = nil
    original = Box.method(:create!)
    Box.define_singleton_method(:create!) do |*args, **kwargs|
      existing = original.call(name: "競合の箱", location: Location.find_by!(name: "冷蔵庫"))
      raise ActiveRecord::RecordNotUnique, "duplicate key"
    end

    registration = build(location_name: "冷蔵庫", box_name: "競合の箱")
    assert registration.save
    assert_equal existing, registration.stock.box
  ensure
    Box.singleton_class.send(:remove_method, :create!)
  end
end
