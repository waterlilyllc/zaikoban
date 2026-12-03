require "test_helper"

class LocationTest < ActiveSupport::TestCase
  fixtures :all

  test "名前があれば有効" do
    assert Location.new(name: "玄関収納", icon: "door_front").valid?
  end

  test "名前が空なら無効" do
    location = Location.new(name: "  ")
    assert_not location.valid?
    assert_includes location.errors.attribute_names, :name
  end

  test "名前の前後の空白を除去する" do
    assert_equal "玄関収納", Location.new(name: "  玄関収納　").name
  end

  test "名前が重複すると無効" do
    location = Location.new(name: locations(:fridge).name)
    assert_not location.valid?
    assert_includes location.errors.attribute_names, :name
  end

  test "アイコンは任意" do
    assert Location.new(name: "物置").valid?
  end

  test "ordered は名前順に並べる" do
    assert_equal Location.order(:name).pluck(:name), Location.ordered.pluck(:name)
    assert_match(/ORDER BY "locations"."name" ASC/, Location.ordered.to_sql)
  end
end
