require "test_helper"

class DesignTokensTest < ActiveSupport::TestCase
  FIX_HTML_PATH = Rails.root.join("docs/ui/stock-list-fixed.html")

  test "COLORS defines all 47 color roles from the FIX HTML with identical names and values" do
    fix_colors = File.read(FIX_HTML_PATH)[/"colors":\s*\{(.*?)\}/m, 1]
                     .scan(/"([a-z-]+)":\s*"(#[0-9a-fA-F]{6})"/)
                     .to_h { |name, hex| [name, hex.downcase] }

    assert_equal 47, fix_colors.size
    assert_equal fix_colors, DesignTokens::COLORS
  end

  test "COLORS keeps TICKET-001 primary and secondary values" do
    assert_equal "#335278", DesignTokens::COLORS["primary"]
    assert_equal "#48654c", DesignTokens::COLORS["secondary"]
  end

  test "COLORS defines surface roles used by the home screen" do
    assert_equal "#fcf9f3", DesignTokens::COLORS["surface"]
    assert_equal "#1c1c18", DesignTokens::COLORS["on-surface"]
    assert_equal "#43474e", DesignTokens::COLORS["on-surface-variant"]
    assert_equal "#c3c6cf", DesignTokens::COLORS["outline-variant"]
  end

  test "every color value is a lowercase 6-digit hex" do
    DesignTokens::COLORS.each do |name, value|
      assert_match(/\A#[0-9a-f]{6}\z/, value, "#{name} must be lowercase #rrggbb")
    end
  end

  test "BORDER_RADIUS follows the FIX HTML scale" do
    expected = { "DEFAULT" => "0.25rem", "lg" => "0.5rem", "xl" => "0.75rem", "full" => "9999px" }
    assert_equal expected, DesignTokens::BORDER_RADIUS
  end

  test "body font families put Noto Sans JP first and end with sans-serif" do
    %w[sans body].each do |key|
      assert_equal ["Noto Sans JP", "sans-serif"], DesignTokens::FONT_FAMILY[key], key
    end
  end

  test "headline and label font families use Plus Jakarta Sans then Noto Sans JP" do
    %w[headline label].each do |key|
      assert_equal ["Plus Jakarta Sans", "Noto Sans JP", "sans-serif"], DesignTokens::FONT_FAMILY[key], key
    end
  end

  test "display font family is kept as an alias of headline for TICKET-001 compatibility" do
    assert_equal DesignTokens::FONT_FAMILY["headline"], DesignTokens::FONT_FAMILY["display"]
  end

  test "theme_extend exposes tokens in Tailwind theme.extend shape" do
    assert_equal(
      {
        "colors" => DesignTokens::COLORS,
        "borderRadius" => DesignTokens::BORDER_RADIUS,
        "fontFamily" => DesignTokens::FONT_FAMILY
      },
      DesignTokens.theme_extend
    )
  end

  test "all tokens are deeply frozen" do
    assert_predicate DesignTokens.theme_extend, :frozen?
    [DesignTokens::COLORS, DesignTokens::BORDER_RADIUS, DesignTokens::FONT_FAMILY].each do |tokens|
      assert_predicate tokens, :frozen?
      tokens.each do |key, value|
        assert_predicate key, :frozen?
        assert_predicate value, :frozen?
        Array(value).each { |item| assert_predicate item, :frozen? }
      end
    end
    assert_raises(FrozenError) { DesignTokens::COLORS["primary"] = "#000000" }
  end
end
