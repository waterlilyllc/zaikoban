require "test_helper"

class BoxTest < ActiveSupport::TestCase
  fixtures :all

  test "場所と名前があれば有効" do
    assert Box.new(location: locations(:pantry), name: "新しい箱").valid?
  end

  test "場所が無ければ無効" do
    box = Box.new(name: "箱A")
    assert_not box.valid?
    assert_includes box.errors.attribute_names, :location
  end

  test "名前が空なら無効" do
    box = Box.new(location: locations(:pantry), name: " ")
    assert_not box.valid?
    assert_includes box.errors.attribute_names, :name
  end

  test "名前の前後の空白を除去する" do
    assert_equal "箱A", Box.new(name: " 箱A　").name
  end

  test "同じ場所に同名の箱は作れない" do
    existing = boxes(:pantry_food_box)
    box = Box.new(location: existing.location, name: existing.name)
    assert_not box.valid?
    assert_includes box.errors.attribute_names, :name
  end

  test "別の場所なら同名の箱を作れる" do
    existing = boxes(:pantry_food_box)
    assert Box.new(location: locations(:closet), name: existing.name).valid?
  end

  test "ordered は名前順に並べる" do
    assert_match(/ORDER BY "boxes"."name" ASC/, Box.ordered.to_sql)
  end

  test "場所は複数の箱を持つ" do
    assert_includes locations(:pantry).boxes, boxes(:pantry_food_box)
  end

  test "箱を持つ場所は削除できない" do
    location = locations(:pantry)
    assert_no_difference "Location.count" do
      assert_not location.destroy
    end
    assert_not_empty location.errors[:base]
  end

  test "箱も在庫も無い場所は削除できる" do
    location = Location.create!(name: "空の場所")
    assert_difference "Location.count", -1 do
      assert location.destroy
    end
  end
end
