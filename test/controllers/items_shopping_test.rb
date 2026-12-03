require "test_helper"

# TICKET-017: アイテム詳細からの「買い物に追加」と追加済みの状態
class ItemsShoppingTest < ActionDispatch::IntegrationTest
  fixtures :all

  FOCUS_RING = "focus-visible:outline-primary".freeze

  def count_queries(&)
    count = 0
    callback = ->(*, payload) { count += 1 unless %w[SCHEMA TRANSACTION].include?(payload[:name]) }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record", &)
    count
  end

  def shopping_control
    css_select("[data-testid=item-actions] [data-item-action=add_to_shopping_list]").sole
  end

  test "未購入の項目が無い品目では「買い物に追加」が有効なボタン（JS なしのフォーム）になる" do
    item = items(:rice)
    get item_path(item)

    form = css_select("[data-testid=item-actions] form").sole
    assert_equal shopping_list_items_path, form["action"]
    assert_equal "post", form["method"]
    assert_equal item.id.to_s, form.css("input[type=hidden][name=item_id]").sole["value"]

    button = shopping_control
    assert_equal "button", button.name
    assert_equal "submit", button["type"]
    assert_nil button["aria-disabled"]
    assert_equal item.id.to_s, button["data-item-id"]
    assert_match(/買い物に追加/, button.text)
    assert_equal "（#{item.name}）", button.css(".sr-only").text.strip
  end

  test "購入済みの項目しか無い品目でも追加できる" do
    get item_path(items(:tissue))

    assert_equal "button", shopping_control.name
  end

  test "未購入の項目がある品目では、買い物リストへのリンクで追加済みを示す" do
    get item_path(items(:milk))

    link = shopping_control
    assert_equal "a", link.name
    assert_equal shopping_list_items_path, link["href"]
    assert_equal "in_shopping_list", link["data-item-state"]
    assert_match(/買い物リストに追加済み/, link.text)
    assert_equal "shopping_cart_checkout", link.css(".material-symbols-outlined[aria-hidden=true]").text.strip
    assert_select "[data-testid=item-actions] form", 0
  end

  test "使う・補充は非活性（準備中）のまま" do
    get item_path(items(:rice))

    %w[use restock].each do |key|
      assert_select "[data-testid=item-actions] button[type=button][aria-disabled=true][data-item-action=?][aria-describedby=item-actions-note]", key
    end
    assert_select "#item-actions-note", "使う・補充は準備中です"
  end

  test "買い物の操作は 44px 以上のタップ領域とフォーカスリングを持つ" do
    %i[rice milk].each do |name|
      get item_path(items(name))
      classes = shopping_control["class"].split
      assert_includes classes, "min-h-11", name
      assert_includes classes, FOCUS_RING, name
    end
  end

  test "追加済みの判定は買い物リストの件数に依らず一定のクエリ数" do
    item = items(:milk)
    get item_path(item)
    before = count_queries { get item_path(item) }

    5.times { |i| ShoppingListItem.create!(item:, purchased_at: (i + 2).days.ago) }
    after = count_queries { get item_path(item) }

    assert_equal before, after
  end

  test "詳細から追加すると詳細に戻り、通知と追加済みの状態が表示される" do
    item = items(:rice)
    get item_path(item)
    form = css_select("[data-testid=item-actions] form").sole
    params = form.css("input[type=hidden]").to_h { |input| [input["name"], input["value"]] }

    post form["action"], params:, headers: { "Referer" => "http://www.example.com#{item_path(item)}" }
    assert_response :see_other
    assert_redirected_to item_path(item)
    follow_redirect!

    assert_select "[data-testid=toast][data-toast-type=notice] p", "#{item.name}を買い物リストに追加しました"
    assert_equal "a", shopping_control.name
  end
end
