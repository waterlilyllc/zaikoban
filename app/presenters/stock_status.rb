# 在庫の「状態」の共通ルールと見た目（ホーム / 備蓄一覧で共有、TICKET-019）。
#
# - 期限の状態: ExpiryLabel.tone / text をそのまま使う（:danger / :warning / :normal、期限なしは nil）
# - 在庫の状態: 品目単位の数量合計（total）と補充目安（threshold）で判定する
#     total <= 0                      → :out    （在庫なし）
#     threshold あり かつ total <= threshold → :low （残りわずか）
#     それ以外                         → :enough （十分）
#   :out / :low を「補充が必要」とし、Item#low_stock? と一致させる。
# - 見た目: 状態 → デザイントークンの配色クラス + アイコンを STYLES に 1 か所で定義する。
#   描画は shared/_status_badge が行い、文言を必ず表示する（色だけで伝えない）。
module StockStatus
  # @!attribute kind [Symbol] :expiry（期限）/ :level（在庫）
  # @!attribute tone [Symbol] STYLES のキー
  # @!attribute text [String] 表示文言
  # @!attribute icon [String] Material Symbols のアイコン名
  # @!attribute classes [String] 配色クラス（DesignTokens）
  Badge = Data.define(:kind, :tone, :text, :icon, :classes)

  LEVEL_TEXTS = { out: "在庫なし", low: "残りわずか", enough: "十分" }.freeze

  STYLES = {
    danger: { classes: "bg-error-container text-on-error-container", icon: "error" },
    warning: { classes: "bg-tertiary-fixed text-on-tertiary-fixed", icon: "schedule" },
    normal: { classes: "bg-surface-container-high text-on-surface-variant", icon: "event" },
    out: { classes: "bg-error-container text-on-error-container", icon: "remove_shopping_cart" },
    low: { classes: "bg-tertiary-fixed text-on-tertiary-fixed", icon: "production_quantity_limits" },
    enough: { classes: "bg-secondary-container text-on-secondary-container", icon: "check_circle" }
  }.transform_values(&:freeze).freeze

  module_function

  # @param total [Numeric, nil] 品目の数量合計（nil は 0）
  # @param threshold [Numeric, nil] 補充の目安（nil は未設定）
  # @return [Symbol] :out / :low / :enough
  def level(total:, threshold:)
    total = total || 0
    if total <= 0
      :out
    elsif threshold && total <= threshold
      :low
    else
      :enough
    end
  end

  # @return [Boolean] 在庫なし・残りわずか（= Item#low_stock?）
  def needs_restock?(total:, threshold:)
    level(total:, threshold:) != :enough
  end

  # @param days_left [Integer, nil] 期限までの日数（期限切れは負、期限なしは nil）
  # @return [Badge, nil]
  def expiry_badge(days_left)
    tone = ExpiryLabel.tone(days_left)
    tone && build(:expiry, tone, ExpiryLabel.text(days_left))
  end

  # @return [Badge]
  def level_badge(total:, threshold:)
    tone = level(total:, threshold:)
    build(:level, tone, LEVEL_TEXTS.fetch(tone))
  end

  # @raise [KeyError] 未知の tone
  def style(tone)
    STYLES.fetch(tone)
  end

  def build(kind, tone, text)
    style = style(tone)
    Badge.new(kind:, tone:, text:, icon: style[:icon], classes: style[:classes])
  end
  private_class_method :build
end
