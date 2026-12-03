# デザイントークン（DesignTokens）をビューへ届けるヘルパ。
module DesignTokensHelper
  ICON_BASE_CLASS = "material-symbols-outlined".freeze
  ICON_FILLED_CLASS = "icon-filled".freeze
  FOCUS_RING_CLASSES = "focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary".freeze

  # リンクやボタンに付ける、キーボード操作時だけ表示されるフォーカス枠のクラス。
  #
  # @return [String]
  def focus_ring_class
    FOCUS_RING_CLASSES
  end

  # Material Symbols Outlined のアイコン要素を返す。
  # 装飾アイコンとして aria-hidden="true" を常に付与する（意味はボタンの
  # aria-label や隣接テキストで伝える）。
  #
  # @param name [String, Symbol] アイコン名（リガチャ。例: "home"）
  # @param filled [Boolean] true で塗りつぶし（FILL 1）表示にする
  # @param html_options [Hash] 追加の HTML 属性。:class は基底クラスに連結する
  # @return [ActiveSupport::SafeBuffer]
  # @raise [ArgumentError] name が空のとき
  def icon(name, filled: false, **html_options)
    raise ArgumentError, "icon name must not be blank" if name.blank?

    classes = token_list(ICON_BASE_CLASS, { ICON_FILLED_CLASS => filled }, html_options.delete(:class))
    aria = (html_options.delete(:aria) || {}).merge(hidden: true)

    tag.span(name.to_s, **html_options, class: classes, aria: aria)
  end

  # Tailwind CDN の `tailwind.config.theme.extend` に埋め込む JSON を返す。
  # `<` `>` `&` を \uXXXX にエスケープするため、<script> 内に直接出力しても脱出しない。
  #
  # @return [ActiveSupport::SafeBuffer]
  def tailwind_theme_extend_json
    ERB::Util.json_escape(DesignTokens.theme_extend.to_json).html_safe
  end
end
