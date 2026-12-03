require "test_helper"

# TICKET-014: 在庫の追加後の完了バナーの表示データ
class RegistrationFollowUpTest < ActiveSupport::TestCase
  test "flash の値（場所名・箱名）から作る" do
    follow_up = RegistrationFollowUp.from_flash("location_name" => "押し入れ", "box_name" => "防災ボックス")

    assert_equal({ location_name: "押し入れ", box_name: "防災ボックス" }, follow_up.prefill)
    assert_equal "押し入れ / 防災ボックス", follow_up.place_label
  end

  test "場所だけ・場所なしでも作る（入力済みの値は空を除く）" do
    only_location = RegistrationFollowUp.from_flash("location_name" => "冷蔵庫")
    assert_equal({ location_name: "冷蔵庫" }, only_location.prefill)
    assert_equal "冷蔵庫", only_location.place_label

    none = RegistrationFollowUp.from_flash({})
    assert_equal({}, none.prefill)
    assert_nil none.place_label
  end

  test "シンボルのキーも受け付ける" do
    assert_equal({ location_name: "冷蔵庫" }, RegistrationFollowUp.from_flash(location_name: "冷蔵庫").prefill)
  end

  test "Hash でなければ nil（バナーを出さない）" do
    assert_nil RegistrationFollowUp.from_flash(nil)
    assert_nil RegistrationFollowUp.from_flash("冷蔵庫")
    assert_nil RegistrationFollowUp.from_flash(["冷蔵庫"])
  end

  test "文字列でない値・想定外のキーは捨てる" do
    follow_up = RegistrationFollowUp.from_flash("location_name" => ["x"], "box_name" => "", "name" => "牛乳")

    assert_equal({}, follow_up.prefill)
  end
end
