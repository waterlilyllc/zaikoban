require "test_helper"

class StocksViewTest < ActionView::TestCase
  StockCardStub = Struct.new(:name, :location_name, :location_icon, :image_url, :remaining_label,
                             :expiry_badge, :level_badge, :url, keyword_init: true) do
    def show_level_badge?
      !level_badge.nil? && level_badge.tone != :enough
    end
  end

  # stocks/index は相対 partial 名（render "header" 等）を使うため、
  # StocksController 配下として描画されるよう controller_path を合わせる
  setup do
    controller.controller_path = "stocks"
    @search = StockSearch.new(nil)
    @filter = StockFilter.new(nil)
    @autofocus_search = false
  end

  def build_stock(**overrides)
    StockCardStub.new(
      name: "牛乳",
      location_name: "冷蔵庫",
      location_icon: "kitchen",
      image_url: "/images/milk.jpg",
      remaining_label: "1/4",
      expiry_badge: StockStatus.expiry_badge(2),
      level_badge: nil,
      url: nil,
      **overrides
    )
  end

  test "index provides the page title via content_for" do
    @stocks = []
    render template: "stocks/index"
    assert_equal "備蓄一覧 - 在庫番", view.content_for(:title)
  end

  test "index renders one card per stock and hides the empty state" do
    @stocks = [build_stock, build_stock(name: "トイレットペーパー", location_name: "納戸")]
    render template: "stocks/index"

    assert_select "main[data-testid=stock-list] article[data-testid=stock-card]", 2
    assert_select "main[data-testid=stock-list] h2", text: "牛乳"
    assert_select "main[data-testid=stock-list] h2", text: "トイレットペーパー"
    assert_select "[data-testid=stock-list-empty]", 0
  end

  [[], [:one_stock]].each do |fixture|
    test "every button has an explicit type and every icon is hidden from AT (#{fixture.size} stocks)" do
      @stocks = fixture.map { build_stock }
      render template: "stocks/index"

      buttons = css_select("button")
      assert buttons.any?
      buttons.each { |b| assert_includes %w[button submit reset], b["type"], "button without type: #{b}" }

      icons = css_select(".material-symbols-outlined")
      assert icons.any?
      icons.each { |i| assert_equal "true", i["aria-hidden"], "icon not hidden: #{i.text}" }
    end
  end

  test "index renders the empty state when there are no stocks" do
    @stocks = []
    render template: "stocks/index"
    assert_select "main[data-testid=stock-list] [data-testid=stock-list-empty]", 1 do
      assert_select "span.material-symbols-outlined", "inventory_2"
      assert_select "p", text: "まだ備蓄がありません"
      assert_select "a[href=?]", "/stocks/new", text: /備蓄を追加する/
    end
    assert_select "[data-testid=stock-card]", 0
  end

  test "stock card renders the FIX card structure" do
    render partial: "stocks/stock_card", locals: { stock: build_stock }

    assert_select "article[data-testid=stock-card]", 1 do
      assert_select "img[src=?][alt=?]", "/images/milk.jpg", ""
      assert_select "h2", "牛乳"
      assert_select "span", text: "冷蔵庫"
      assert_select "span.material-symbols-outlined", text: "kitchen"
      assert_select "span.material-symbols-outlined", text: "chevron_right"
      assert_select "span", text: "1/4"
      assert_select "span", text: "残り"
      assert_select "[data-testid=stock-card-expiry]", text: /残り2日/
    end
  end

  test "stock card has a full-card detail link labelled with the stock name" do
    render partial: "stocks/stock_card", locals: { stock: build_stock }
    assert_select "article > a[data-testid=stock-card-link][href=?][aria-label=?]", "#", "牛乳の詳細"
    assert_select "a[data-testid=stock-card-link][class*=?]", "inset-0"
  end

  test "stock card detail link uses the given url" do
    render partial: "stocks/stock_card", locals: { stock: build_stock, url: "/stocks/1" }
    assert_select "a[data-testid=stock-card-link][href=?]", "/stocks/1"
  end

  test "stock card 使った button stays inert above the card link without a use path" do
    render partial: "stocks/stock_card", locals: { stock: build_stock }
    assert_select "div.relative.z-10 > button[type=button][data-testid=stock-card-use-button][data-stock-action=use]", "使った"
    assert_select "form", 0
  end

  # TICKET-010: 保存済みの在庫は「使った」でその在庫を 1 使う
  StockCardWithUsePath = Struct.new(*StockCardStub.members, :use_path, keyword_init: true) do
    def show_level_badge? = false
  end

  test "stock card 使った button posts to the use path with an accessible name" do
    stock = StockCardWithUsePath.new(**build_stock.to_h, use_path: "/stocks/7/consumption")

    render partial: "stocks/stock_card", locals: { stock: }

    assert_select "div.relative.z-10 > form[action=?][method=post]", "/stocks/7/consumption" do
      assert_select "button[type=submit][data-testid=stock-card-use-button][data-stock-action=use][aria-label=?]", "使った：牛乳（冷蔵庫）", text: "使った"
    end
  end

  test "stock card renders a placeholder when image_url is nil" do
    render partial: "stocks/stock_card", locals: { stock: build_stock(image_url: nil) }
    assert_select "img", 0
    assert_select "[data-testid=stock-card-image-placeholder][aria-hidden=true]", 1
  end

  test "stock card omits the expiry badge when expiry_badge is nil" do
    render partial: "stocks/stock_card", locals: { stock: build_stock(expiry_badge: nil) }
    assert_select "[data-testid=stock-card-expiry]", 0
  end

  test "stock card escapes the stock name" do
    render partial: "stocks/stock_card", locals: { stock: build_stock(name: "<script>alert(1)</script>") }
    assert_not_includes rendered, "<script>alert(1)</script>"
    assert_select "h2", "<script>alert(1)</script>"
  end

  # --- TICKET-006 ---

  # --- TICKET-019（共通の状態バッジ） ---

  { -1 => :danger, 5 => :warning, 30 => :normal }.each do |days, tone|
    test "expiry badge uses the shared status colors for #{tone} tone" do
      badge = StockStatus.expiry_badge(days)
      render partial: "stocks/stock_card", locals: { stock: build_stock(expiry_badge: badge) }
      assert_select "[data-testid=stock-card-expiry][data-kind=expiry][data-tone=?]", tone.to_s do |el|
        classes = el.first["class"].split
        badge.classes.split.each { |c| assert_includes classes, c }
        assert_includes classes, "text-[10px]"
      end
      assert_includes css_select("[data-testid=stock-card-expiry]").first.text, badge.text
    end
  end

  test "stock card shows the level badge for out and low items" do
    { [0, nil] => "在庫なし", [1, 2] => "残りわずか" }.each do |(total, threshold), text|
      render partial: "stocks/stock_card", locals: { stock: build_stock(level_badge: StockStatus.level_badge(total:, threshold:)) }
      assert_select "[data-testid=stock-card-level][data-kind=level]", text: /#{text}/
    end
  end

  test "stock card hides the level badge when stock is enough" do
    render partial: "stocks/stock_card", locals: { stock: build_stock(level_badge: StockStatus.level_badge(total: 5, threshold: 1)) }
    assert_select "[data-testid=stock-card-level]", 0
  end

  test "stock card shows the location icon given by the stock" do
    render partial: "stocks/stock_card", locals: { stock: build_stock(location_icon: "inventory_2") }
    assert_select "span.material-symbols-outlined", text: "inventory_2"
    assert_select "span.material-symbols-outlined", text: "kitchen", count: 0
  end

  test "stock card links to stock.url when no url local is given" do
    render partial: "stocks/stock_card", locals: { stock: build_stock(url: "/stocks/9") }
    assert_select "a[data-testid=stock-card-link][href=?]", "/stocks/9"
  end

  test "url local takes precedence over stock.url" do
    render partial: "stocks/stock_card", locals: { stock: build_stock(url: "/stocks/9"), url: "/x" }
    assert_select "a[data-testid=stock-card-link][href=?]", "/x"
  end

  test "stock card link shows a focus ring for keyboard users" do
    render partial: "stocks/stock_card", locals: { stock: build_stock }
    link_classes = css_select("a[data-testid=stock-card-link]").first["class"].split
    assert_includes link_classes, "focus-visible:ring-2"
    assert_includes link_classes, "focus-visible:ring-primary"
  end

  test "index renders presenter-wrapped stored stocks" do
    today = Date.current
    @stocks = Stock.includes(:item, :location, box: :location).by_expiry.map { |s| StockCardPresenter.new(s, today:) }
    render template: "stocks/index"

    assert_select "article[data-testid=stock-card]", Stock.count
    assert_select "h2", text: "牛乳"
    assert_select "span", text: "押し入れ / 防災ボックス"
  end
end
