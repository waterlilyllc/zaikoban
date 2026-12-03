require "test_helper"

class StockRegistrationTest < ActiveSupport::TestCase
  fixtures :all

  def build(**overrides)
    StockRegistration.new({ name: "缶詰", quantity: "3", unit: "個", expires_on: "", location_id: "", box_id: "" }.merge(overrides))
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
    "1.005" => "量は小数第2位までで入力してください"
  }.each do |input, message|
    test "quantity #{input.inspect} is #{message || "valid"}" do
      errors = errors_for(build(quantity: input), :quantity)
      message ? assert_equal([message], errors) : assert_empty(errors)
    end
  end

  test "quantity_value converts to BigDecimal" do
    assert_equal BigDecimal("1.5"), build(quantity: " 1.5 ").quantity_value
    assert_nil build(quantity: "abc").quantity_value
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

  test "location and box must exist" do
    assert_equal ["場所が見つかりません"], errors_for(build(location_id: "0"), :location_id)
    assert_equal ["箱が見つかりません"], errors_for(build(box_id: "0"), :box_id)
  end

  test "box must belong to the selected location" do
    registration = build(location_id: locations(:fridge).id.to_s, box_id: boxes(:pantry_food_box).id.to_s)
    assert_equal ["箱は選んだ場所にあるものを選んでください"], errors_for(registration, :box_id)
  end

  test "box with its own location is valid" do
    registration = build(location_id: locations(:pantry).id.to_s, box_id: boxes(:pantry_food_box).id.to_s)
    assert registration.valid?, registration.errors.full_messages.inspect
  end

  # --- 1.2 登録 ---

  test "save creates a new item with the unit and a stock" do
    registration = build(name: " 缶詰 ", quantity: "2.5", unit: "缶", expires_on: "2027-01-10",
                         location_id: locations(:pantry).id.to_s)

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

  test "box only fills the location from the box" do
    registration = build(box_id: boxes(:closet_disaster_box).id.to_s)
    assert registration.save
    assert_equal locations(:closet), registration.stock.location
    assert_equal boxes(:closet_disaster_box), registration.stock.box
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
    registration = failing.new(name: "ロールバック品", quantity: "1")

    assert_no_difference %w[Item.count Stock.count] do
      assert_not registration.save
    end
    assert_predicate registration.errors[:quantity], :any?
    assert_nil Item.find_by(name: "ロールバック品")
    assert_nil registration.stock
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
end
