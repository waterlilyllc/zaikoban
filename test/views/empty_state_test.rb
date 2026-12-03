require "test_helper"

# TICKET-018: 共通の空状態 shared/_empty_state
class EmptyStateTest < ActionView::TestCase
  FOCUS_RING = "focus-visible:outline-primary".freeze

  def render_empty(**locals)
    render partial: "shared/empty_state", locals: { testid: "x-empty", icon: "inventory_2", title: "まだ備蓄がありません", **locals }
  end

  test "renders an icon hidden from assistive tech and the title as text" do
    render_empty

    assert_select "div[data-testid=x-empty]", 1 do
      assert_select ".material-symbols-outlined[aria-hidden=true]", "inventory_2"
      assert_select "p[data-testid=empty-state-title]", "まだ備蓄がありません"
      assert_select "[data-testid=empty-state-description]", 0
      assert_select "a", 0
    end
  end

  test "does not introduce headings" do
    render_empty(description: "説明", action: { label: "追加", path: "/stocks/new" })

    assert_select "h1, h2, h3, h4, h5, h6", 0
  end

  test "renders the optional description" do
    render_empty(description: "最初の備蓄を登録しましょう")

    assert_select "p[data-testid=empty-state-description]", "最初の備蓄を登録しましょう"
  end

  test "renders the optional action as a 44px link with a focus ring" do
    render_empty(action: { label: "備蓄を追加する", path: "/stocks/new", icon: "add", testid: "x-empty-action" })

    assert_select "a[href=?][data-testid=x-empty-action]", "/stocks/new", text: /備蓄を追加する/ do |links|
      classes = links.first["class"].split
      assert_includes classes, "min-h-11"
      assert_includes classes, FOCUS_RING
      assert_select ".material-symbols-outlined[aria-hidden=true]", "add"
    end
  end

  test "action testid defaults to empty-state-action" do
    render_empty(action: { label: "追加", path: "/x" })

    assert_select "a[data-testid=empty-state-action][href=?]", "/x"
  end

  test "regular and compact sizes use different token classes" do
    render_empty
    regular = css_select("[data-testid=x-empty]").first["class"].split
    assert_includes regular, "p-8"
    assert_includes regular, "bg-surface-container-lowest"

    render_empty(compact: true)
    compact = css_select("[data-testid=x-empty]").last["class"].split
    assert_includes compact, "p-4"
    assert_includes compact, "bg-surface-container-low"
  end

  test "escapes text" do
    render_empty(title: "<b>t</b>", description: "<i>d</i>", action: { label: "<u>a</u>", path: "/x" })

    assert_not_includes rendered, "<b>t</b>"
    assert_not_includes rendered, "<i>d</i>"
    assert_not_includes rendered, "<u>a</u>"
    assert_includes rendered, "&lt;b&gt;t&lt;/b&gt;"
  end
end
