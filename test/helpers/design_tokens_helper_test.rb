require "test_helper"
require "minitest/mock"

class DesignTokensHelperTest < ActionView::TestCase
  # --- tailwind_theme_extend_json ---

  test "tailwind_theme_extend_json is parseable JSON equal to DesignTokens.theme_extend" do
    assert_equal DesignTokens.theme_extend, JSON.parse(tailwind_theme_extend_json)
  end

  test "tailwind_theme_extend_json is html_safe so ERB does not double-escape it" do
    assert_predicate tailwind_theme_extend_json, :html_safe?
  end

  test "tailwind_theme_extend_json escapes characters that could break out of a script tag" do
    malicious = { "colors" => { "x" => "</script><script>alert(1)</script>&" } }

    DesignTokens.stub(:theme_extend, malicious) do
      json = tailwind_theme_extend_json
      assert_not_includes json, "</script>"
      assert_not_includes json, "<"
      assert_not_includes json, "&"
      assert_equal malicious, JSON.parse(json)
    end
  end

  # --- icon ---

  test "icon renders a Material Symbols span hidden from assistive technology" do
    assert_dom_equal(
      %(<span class="material-symbols-outlined" aria-hidden="true">home</span>),
      icon("home")
    )
  end

  test "icon accepts a symbol name" do
    assert_dom_equal(
      %(<span class="material-symbols-outlined" aria-hidden="true">shopping_cart</span>),
      icon(:shopping_cart)
    )
  end

  test "icon with filled: true adds the fill modifier class" do
    assert_dom_equal(
      %(<span class="material-symbols-outlined icon-filled" aria-hidden="true">home</span>),
      icon("home", filled: true)
    )
  end

  test "icon appends extra classes and passes through other html attributes" do
    assert_dom_equal(
      %(<span class="material-symbols-outlined icon-filled text-primary" aria-hidden="true" data-role="nav">home</span>),
      icon("home", filled: true, class: "text-primary", data: { role: "nav" })
    )
  end

  test "icon keeps aria-hidden even if aria options are given" do
    html = icon("home", aria: { hidden: false, label: "x" })
    assert_includes html, %(aria-hidden="true")
  end

  test "icon escapes HTML special characters in the name" do
    html = icon(%(<script>alert("x")</script>))
    assert_not_includes html, "<script>"
    assert_includes html, "&lt;script&gt;"
  end

  test "icon raises ArgumentError for a blank name" do
    assert_raises(ArgumentError) { icon("") }
    assert_raises(ArgumentError) { icon(nil) }
  end

  # --- focus_ring_class ---

  test "focus_ring_class shows a primary-colored outline only on keyboard focus" do
    classes = focus_ring_class.split

    assert_includes classes, "focus-visible:outline"
    assert_includes classes, "focus-visible:outline-2"
    assert_includes classes, "focus-visible:outline-offset-2"
    assert_includes classes, "focus-visible:outline-primary"
    assert classes.all? { |c| c.start_with?("focus-visible:") }, "must not show the ring on pointer focus"
  end
end
