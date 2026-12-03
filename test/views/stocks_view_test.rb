require "test_helper"

class StocksViewTest < ActionView::TestCase
  StockCardStub = Struct.new(:name, :location_name, :image_url, :remaining_label, :expiry_label, keyword_init: true)

  # stocks/index は相対 partial 名（render "header" 等）を使うため、
  # StocksController 配下として描画されるよう controller_path を合わせる
  setup { controller.controller_path = "stocks" }

  def build_stock(**overrides)
    StockCardStub.new(
      name: "牛乳",
      location_name: "冷蔵庫",
      image_url: "/images/milk.jpg",
      remaining_label: "1/4",
      expiry_label: "残り2日",
      **overrides
    )
  end

  test "index provides the page title via content_for" do
    @stocks = []
    render template: "stocks/index"
    assert_equal "備蓄一覧 - 在庫番", view.content_for(:title)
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
      assert_select "[data-testid=stock-card-expiry]", "残り2日"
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

  test "stock card 使った button is an async-ready button above the card link" do
    render partial: "stocks/stock_card", locals: { stock: build_stock }
    assert_select "div.relative.z-10 > button[type=button][data-testid=stock-card-use-button][data-stock-action=use]", "使った"
  end

  test "stock card renders a placeholder when image_url is nil" do
    render partial: "stocks/stock_card", locals: { stock: build_stock(image_url: nil) }
    assert_select "img", 0
    assert_select "[data-testid=stock-card-image-placeholder][aria-hidden=true]", 1
  end

  test "stock card omits the expiry badge when expiry_label is nil" do
    render partial: "stocks/stock_card", locals: { stock: build_stock(expiry_label: nil) }
    assert_select "[data-testid=stock-card-expiry]", 0
  end

  test "stock card escapes the stock name" do
    render partial: "stocks/stock_card", locals: { stock: build_stock(name: "<script>alert(1)</script>") }
    assert_not_includes rendered, "<script>alert(1)</script>"
    assert_select "h2", "<script>alert(1)</script>"
  end
end
