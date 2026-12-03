require "test_helper"

class ShoppingListItemsViewTest < ActionView::TestCase
  EntryStub = Struct.new(:id, :name, :purchased?, :toggle_label, :quantity_label, :linked?, :stock_label,
                         :low_stock?, :purchased_at_label, keyword_init: true)

  setup { controller.controller_path = "shopping_list_items" }

  def unpurchased(**overrides)
    EntryStub.new(id: 1, name: "牛乳", purchased?: false, toggle_label: "牛乳 購入済み", quantity_label: "2本",
                  linked?: true, stock_label: "在庫 1/4本", low_stock?: true, purchased_at_label: nil, **overrides)
  end

  def purchased(**overrides)
    EntryStub.new(id: 9, name: "卵", purchased?: true, toggle_label: "卵 購入済み", quantity_label: nil,
                  linked?: false, stock_label: nil, low_stock?: false, purchased_at_label: "12/2 18:00 購入", **overrides)
  end

  def render_index(unpurchased: [], purchased: [])
    @unpurchased = unpurchased
    @purchased = purchased
    render template: "shopping_list_items/index"
  end

  # --- 画面構造 -------------------------------------------------------------

  test "モバイル幅で中央寄せし、ボトムナビ分の下部余白を持つ" do
    render_index
    assert_select "[data-testid=shopping-list-root].max-w-md.mx-auto.pb-28", 1
  end

  test "ヘッダーはホームへ戻るリンクと画面名を持つ" do
    render_index
    assert_select "header[data-testid=shopping-list-header]" do
      assert_select "a[href=?][aria-label=ホームへ戻る]", root_path
      assert_select "h1", "買い物リスト"
    end
  end

  test "未購入 → 購入済みの順に、見出しと関連付いたセクションを持つ" do
    render_index
    keys = css_select("section[data-testid^=shopping-list-section-]").map { |s| s["data-testid"] }
    assert_equal %w[shopping-list-section-unpurchased shopping-list-section-purchased], keys

    %w[unpurchased purchased].each do |key|
      section = css_select("section[data-testid=shopping-list-section-#{key}]").first
      heading = css_select("##{section['aria-labelledby']}").first
      assert_not_nil heading, "#{key} の見出しが aria-labelledby で関連付いていない"
      assert_equal "h2", heading.name
    end
    assert_select "#shopping-list-unpurchased-heading", text: /未購入/
    assert_select "#shopping-list-purchased-heading", text: /購入済み/
  end

  test "ボトムナビは買い物を現在ページとし、ホームと備蓄へリンクする" do
    render_index
    assert_select "nav[data-testid=shopping-list-bottom-nav][aria-label=メインナビゲーション]" do
      assert_select "a[href=?]", root_path, text: /ホーム/
      assert_select "a[href=?]", stocks_path, text: /備蓄/
      assert_select "a[href=?][aria-current=page]", shopping_list_items_path, text: /買い物/
    end
  end

  test "ヘッダーとボトムナビのリンクは共有のフォーカスリングを持つ" do
    render_index
    links = css_select("header a[href], nav[data-testid=shopping-list-bottom-nav] a[href]")
    assert_operator links.size, :>=, 4
    links.each do |link|
      assert_includes link["class"], DesignTokensHelper::FOCUS_RING_CLASSES, "#{link['href']} にフォーカスリングが無い"
    end
  end

  # --- 項目表示 -------------------------------------------------------------

  test "未購入の件数を見出しに表示する" do
    render_index(unpurchased: [unpurchased, unpurchased(id: 2, name: "卵")])
    assert_select "#shopping-list-unpurchased-heading", text: /2件/
  end

  test "項目はリスト構造で、品名・数量・在庫（少なめ強調）を表示する" do
    render_index(unpurchased: [unpurchased])
    assert_select "section[data-testid=shopping-list-section-unpurchased] ul > li[data-testid=shopping-list-item]", 1 do
      assert_select "[data-testid=shopping-list-item-name]", "牛乳"
      assert_select "[data-testid=shopping-list-item-quantity]", "2本"
      assert_select "[data-testid=shopping-list-item-stock][data-low-stock=true]", text: /在庫 1\/4本/
      assert_select "[data-testid=shopping-list-item-stock]", text: /少なめ/
    end
  end

  test "未紐づけ・数量なしの項目は在庫と数量を表示しない" do
    render_index(unpurchased: [unpurchased(linked?: false, stock_label: nil, low_stock?: false, quantity_label: nil)])
    assert_select "[data-testid=shopping-list-item-stock]", 0
    assert_select "[data-testid=shopping-list-item-quantity]", 0
  end

  test "購入済みは購入日時を表示し、打ち消し線で区別する" do
    render_index(purchased: [purchased])
    assert_select "section[data-testid=shopping-list-section-purchased] li[data-testid=shopping-list-item]" do
      assert_select "[data-testid=shopping-list-item-name].line-through", "卵"
      assert_select "[data-testid=shopping-list-item-purchased-at]", "12/2 18:00 購入"
    end
  end

  test "各項目は識別子と購入状態を持つ" do
    render_index(unpurchased: [unpurchased], purchased: [purchased])
    assert_select "li#shopping_list_item_1[data-shopping-list-item-id='1'][data-purchased=false]", 1
    assert_select "li#shopping_list_item_9[data-shopping-list-item-id='9'][data-purchased=true]", 1
  end

  # --- チェック操作（TICKET-016） -------------------------------------------

  def toggle_form(id)
    css_select("#shopping_list_item_#{id} form").sole
  end

  test "未購入項目のチェックは購入済みにする操作（POST）を送信する" do
    render_index(unpurchased: [unpurchased])
    form = toggle_form(1)
    assert_equal shopping_list_item_purchase_path(1), form["action"]
    assert_equal "post", form["method"]
    assert_empty form.css("input[name=_method]")
  end

  test "購入済み項目のチェックは未購入に戻す操作（DELETE）を送信する" do
    render_index(purchased: [purchased])
    form = toggle_form(9)
    assert_equal shopping_list_item_purchase_path(9), form["action"]
    assert_equal "delete", form.css("input[name=_method]").sole["value"]
  end

  test "チェックは押下状態と一定の名前を持つトグルボタン" do
    render_index(unpurchased: [unpurchased], purchased: [purchased])
    assert_select "#shopping_list_item_1 button[type=submit][data-testid=shopping-list-item-toggle][data-shopping-list-item-status][aria-pressed=false]", 1 do
      assert_select ".sr-only", "牛乳 購入済み"
    end
    assert_select "#shopping_list_item_9 button[data-testid=shopping-list-item-toggle][aria-pressed=true]", 1 do
      assert_select ".sr-only", "卵 購入済み"
    end
  end

  test "チェックのアイコンは状態で切り替わり、支援技術から隠す" do
    render_index(unpurchased: [unpurchased], purchased: [purchased])
    assert_select "#shopping_list_item_1 button .material-symbols-outlined[aria-hidden=true]", text: "radio_button_unchecked"
    assert_select "#shopping_list_item_9 button .material-symbols-outlined[aria-hidden=true]", text: "check_circle"
  end

  test "チェックは 44px 以上のタップ領域とフォーカスリングを持つ" do
    render_index(unpurchased: [unpurchased], purchased: [purchased])
    buttons = css_select("button[data-testid=shopping-list-item-toggle]")
    assert_equal 2, buttons.size
    buttons.each do |button|
      classes = button["class"].split
      assert_includes classes, "h-11"
      assert_includes classes, "w-11"
      assert_includes button["class"], DesignTokensHelper::FOCUS_RING_CLASSES
    end
  end

  test "品名はエスケープされる" do
    render_index(unpurchased: [unpurchased(name: "<b>牛乳</b>")])
    assert_includes rendered, "&lt;b&gt;牛乳&lt;/b&gt;"
  end

  # --- 空状態 ---------------------------------------------------------------

  test "各セクションが空なら空状態を表示する" do
    render_index
    assert_select "[data-testid=shopping-list-unpurchased-empty]", text: /買うものはありません/
    assert_select "[data-testid=shopping-list-purchased-empty]", text: /購入済みの項目はまだありません/
    assert_select "li[data-testid=shopping-list-item]", 0
  end

  test "項目があるセクションには空状態を表示しない" do
    render_index(unpurchased: [unpurchased], purchased: [purchased])
    assert_select "[data-testid$=-empty]", 0
  end
end
