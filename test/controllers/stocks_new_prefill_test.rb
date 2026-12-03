require "test_helper"

# TICKET-014: 追加フォームの入力済みの値（「続けて追加」で場所・箱を引き継ぐ）
class StocksNewPrefillTest < ActionDispatch::IntegrationTest
  def field_value(name)
    css_select("input[name='stock[#{name}]']").sole["value"]
  end

  test "場所名・箱名のクエリで場所・箱の欄を入力済みにする" do
    get new_stock_path(location_name: "押し入れ", box_name: "防災ボックス")

    assert_response :success
    assert_equal "押し入れ", field_value(:location_name)
    assert_equal "防災ボックス", field_value(:box_name)
  end

  test "品名（TICKET-018）・場所・箱以外の値は入力済みにしない" do
    get new_stock_path(name: "牛乳", quantity: "3", unit: "本", expires_on: "2030-01-01", location_name: "冷蔵庫")

    assert_equal "牛乳", field_value(:name)
    assert_nil field_value(:quantity)
    assert_nil field_value(:unit)
    assert_nil field_value(:expires_on)
    assert_equal "冷蔵庫", field_value(:location_name)
  end

  test "文字列でない値は無視して空のフォームを表示する" do
    get "/stocks/new?name[]=a&location_name[]=a&box_name[x]=b"

    assert_response :success
    assert_nil field_value(:name)
    assert_nil field_value(:location_name)
    assert_nil field_value(:box_name)
  end

  test "入力済みの値はエスケープされる" do
    get new_stock_path(location_name: %("><script>alert(1)</script>))

    assert_not_includes response.body, "<script>alert(1)</script>"
    assert_equal %("><script>alert(1)</script>), field_value(:location_name)
  end

  test "クエリが無ければ空のフォーム（エラーの概要も出さない）" do
    get new_stock_path

    assert_nil field_value(:location_name)
    assert_select "[data-testid=stock-form-errors]", 0
  end
end
