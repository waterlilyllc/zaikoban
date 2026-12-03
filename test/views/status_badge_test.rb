require "test_helper"

class StatusBadgeTest < ActionView::TestCase
  test "renders text, icon hidden from AT, data attributes and token classes" do
    render partial: "shared/status_badge", locals: { badge: StockStatus.expiry_badge(2), testid: "x-badge" }

    assert_select "span[data-testid=x-badge][data-kind=expiry][data-tone=danger]", 1 do |span|
      classes = span.first["class"].split
      assert_includes classes, "bg-error-container"
      assert_includes classes, "text-on-error-container"
      assert_select "span.material-symbols-outlined[aria-hidden=true]", StockStatus::STYLES[:danger][:icon]
    end
    assert_includes css_select("[data-testid=x-badge]").first.text, "残り2日"
  end

  test "defaults to the status-badge testid and md size" do
    render partial: "shared/status_badge", locals: { badge: StockStatus.level_badge(total: 0, threshold: nil) }
    assert_select "span[data-testid=status-badge][data-kind=level][data-tone=out][class*=?]", "text-xs"
    assert_includes rendered, "在庫なし"
  end

  test "sm size uses the compact card text size" do
    render partial: "shared/status_badge", locals: { badge: StockStatus.expiry_badge(10), size: :sm }
    assert_select "span[data-testid=status-badge][class*=?]", "text-[10px]"
  end

  test "badge text is escaped" do
    badge = StockStatus::Badge.new(kind: :expiry, tone: :normal, text: "<b>x</b>", icon: "event", classes: "bg-surface text-on-surface")
    render partial: "shared/status_badge", locals: { badge: }
    assert_not_includes rendered, "<b>x</b>"
  end
end
