require "test_helper"

# TICKET-014: 在庫の追加後の品目詳細に出す完了バナー（「続けて追加」「一覧へ」）
class RegistrationFollowUpFlowTest < ActionDispatch::IntegrationTest
  FOCUS_RING = "focus-visible:outline-primary".freeze

  def register(**stock)
    post stocks_path, params: { stock: { name: "サバ缶", quantity: "2", **stock } }
    assert_response :see_other
    follow_redirect!
    assert_response :success
  end

  def banner
    css_select("[data-testid=registration-follow-up]").sole
  end

  test "追加の直後の品目詳細に、続けて追加・一覧へのリンクを持つ完了バナーを出す" do
    register

    assert_select "[data-testid=toast][data-toast-type=notice] p", "サバ缶を登録しました"
    section = banner
    assert_equal "section", section.name
    heading = section.css("h2").sole
    assert_equal heading["id"], section["aria-labelledby"]
    assert_nil section["role"], "結果の読み上げはトーストが担う（live region にしない）"
    assert_nil section["aria-live"]

    assert_equal new_stock_path, section.css("a[data-testid=follow-up-continue]").sole["href"]
    assert_equal stocks_path, section.css("a[data-testid=follow-up-list]").sole["href"]
    assert_includes section.css("a[data-testid=follow-up-continue]").sole.text, "続けて追加"
    assert_includes section.css("a[data-testid=follow-up-list]").sole.text, "一覧へ"
  end

  test "「続けて追加」は登録した在庫の場所・箱を引き継ぎ、補足に表示する" do
    register(location_name: "押し入れ", box_name: "防災ボックス")

    link = banner.css("a[data-testid=follow-up-continue]").sole
    assert_equal new_stock_path(location_name: "押し入れ", box_name: "防災ボックス"), link["href"]
    assert_includes banner.css("[data-testid=follow-up-place]").sole.text, "押し入れ / 防災ボックス"

    get link["href"]
    assert_equal "押し入れ", css_select("input[name='stock[location_name]']").sole["value"]
    assert_equal "防災ボックス", css_select("input[name='stock[box_name]']").sole["value"]
  end

  test "箱だけで登録したときは箱の場所も引き継ぐ" do
    register(box_name: "防災ボックス")

    assert_equal new_stock_path(location_name: "押し入れ", box_name: "防災ボックス"),
                 banner.css("a[data-testid=follow-up-continue]").sole["href"]
  end

  test "場所なしで登録したときは補足を出さない" do
    register

    assert_empty banner.css("[data-testid=follow-up-place]")
  end

  test "再読み込み・別経路で開いた品目詳細には出さない" do
    register
    item_page = path

    get item_page
    assert_select "[data-testid=registration-follow-up]", 0

    get item_path(items(:milk))
    assert_select "[data-testid=registration-follow-up]", 0
  end

  test "リンクとボタンは 44px 以上・フォーカスリング・装飾アイコンの読み上げ除外" do
    register

    controls = banner.css("a, button")
    assert_equal 3, controls.size
    controls.each do |control|
      classes = control["class"].split
      assert_includes classes, "min-h-11"
      assert_includes classes, FOCUS_RING
      control.css(".material-symbols-outlined").each { |icon| assert_equal "true", icon["aria-hidden"] }
    end
  end

  test "閉じるボタンは JS が有効なときだけ表示し、閉じたら本文へフォーカスを移す" do
    register

    button = banner.css("button[type=button][data-follow-up-close]").sole
    assert button.key?("hidden"), "JS が無効なら閉じるボタンを出さない"
    assert_equal "完了の案内を閉じる", button["aria-label"]
    assert_select "main#item-detail-main[tabindex='-1']"
    script = css_select("script").map(&:text).find { |text| text.include?("data-follow-up-close") }
    assert script, "閉じるボタンを結び付けるインラインスクリプト"
    assert_includes script, "item-detail-main"
  end
end
