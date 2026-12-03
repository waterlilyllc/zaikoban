module StocksHelper
  # 期限バッジの緊急度（StockCardPresenter#expiry_tone）→ デザイントークンの配色
  EXPIRY_TONE_CLASSES = {
    danger: "bg-error-container text-on-error-container",
    warning: "bg-tertiary-fixed text-on-tertiary-fixed-variant",
    normal: "bg-surface-container-high text-on-surface-variant"
  }.freeze

  # @param tone [Symbol, String, nil] 想定外・nil は :normal の配色
  # @return [String]
  def expiry_badge_tone_classes(tone)
    EXPIRY_TONE_CLASSES.fetch(tone&.to_sym, EXPIRY_TONE_CLASSES[:normal])
  end
end
