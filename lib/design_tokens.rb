# frozen_string_literal: true

# 在庫番 UI のデザイントークン（単一定義元）。
#
# 値の基準は FIX HTML（docs/ui/stock-list-fixed.html）の tailwind.config。
# レイアウトは DesignTokensHelper#tailwind_theme_extend_json 経由で
# Tailwind CDN の theme.extend にこの値を流し込むため、ビュー側では
# `bg-surface` / `text-on-surface-variant` / `rounded-xl` / `font-headline`
# などのトークン由来クラスのみを使用する。
module DesignTokens
  # Material Design 3 系のカラーロール（47 色）。キーは Tailwind のクラス名になる。
  COLORS = {
    # Primary
    "primary" => "#335278",
    "on-primary" => "#ffffff",
    "primary-container" => "#4c6a92",
    "on-primary-container" => "#dde9ff",
    "primary-fixed" => "#d3e3ff",
    "primary-fixed-dim" => "#aac8f5",
    "on-primary-fixed" => "#001c39",
    "on-primary-fixed-variant" => "#29486e",
    "inverse-primary" => "#aac8f5",
    # Secondary
    "secondary" => "#48654c",
    "on-secondary" => "#ffffff",
    "secondary-container" => "#c7e8c8",
    "on-secondary-container" => "#4c6a50",
    "secondary-fixed" => "#c9ebcb",
    "secondary-fixed-dim" => "#aecfaf",
    "on-secondary-fixed" => "#04210d",
    "on-secondary-fixed-variant" => "#304d35",
    # Tertiary
    "tertiary" => "#784400",
    "on-tertiary" => "#ffffff",
    "tertiary-container" => "#9a5902",
    "on-tertiary-container" => "#ffe4cf",
    "tertiary-fixed" => "#ffdcbf",
    "tertiary-fixed-dim" => "#ffb873",
    "on-tertiary-fixed" => "#2d1600",
    "on-tertiary-fixed-variant" => "#6a3b00",
    # Error
    "error" => "#ba1a1a",
    "on-error" => "#ffffff",
    "error-container" => "#ffdad6",
    "on-error-container" => "#93000a",
    # Surface / Background
    "background" => "#fcf9f3",
    "on-background" => "#1c1c18",
    "surface" => "#fcf9f3",
    "surface-bright" => "#fcf9f3",
    "surface-dim" => "#dcdad4",
    "surface-tint" => "#426087",
    "surface-variant" => "#e5e2dc",
    "surface-container-lowest" => "#ffffff",
    "surface-container-low" => "#f6f3ed",
    "surface-container" => "#f0eee8",
    "surface-container-high" => "#ebe8e2",
    "surface-container-highest" => "#e5e2dc",
    "on-surface" => "#1c1c18",
    "on-surface-variant" => "#43474e",
    "inverse-surface" => "#31312d",
    "inverse-on-surface" => "#f3f0ea",
    # Outline
    "outline" => "#73777f",
    "outline-variant" => "#c3c6cf"
  }.freeze

  # 角丸スケール。`rounded` / `rounded-lg` / `rounded-xl` / `rounded-full` に対応する。
  BORDER_RADIUS = {
    "DEFAULT" => "0.25rem",
    "lg" => "0.5rem",
    "xl" => "0.75rem",
    "full" => "9999px"
  }.freeze

  BODY_FONT_STACK = ["Noto Sans JP", "sans-serif"].freeze
  HEADLINE_FONT_STACK = ["Plus Jakarta Sans", "Noto Sans JP", "sans-serif"].freeze

  # フォントファミリ。本文は Noto Sans JP を優先し、見出し・ラベルは欧文に
  # Plus Jakarta Sans、和文に Noto Sans JP を使う。
  # `display` は TICKET-001 の `font-display` 互換エイリアス（新規利用は `font-headline`）。
  FONT_FAMILY = {
    "sans" => BODY_FONT_STACK,
    "body" => BODY_FONT_STACK,
    "headline" => HEADLINE_FONT_STACK,
    "label" => HEADLINE_FONT_STACK,
    "display" => HEADLINE_FONT_STACK
  }.freeze

  THEME_EXTEND = {
    "colors" => COLORS,
    "borderRadius" => BORDER_RADIUS,
    "fontFamily" => FONT_FAMILY
  }.freeze
  private_constant :THEME_EXTEND

  # Tailwind の theme.extend と同じ形のトークン一式を返す。
  #
  # @return [Hash{String => Hash}] frozen
  def self.theme_extend
    THEME_EXTEND
  end
end
