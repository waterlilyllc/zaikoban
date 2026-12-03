# アイテム詳細画面（items/show）の表示値を作るプレゼンタ（TICKET-008）。
#
# item は stocks / location / box.location を事前読み込み済みで渡す
# （ItemsController#show）。読み込み済みなら、ここでは追加のクエリを出さない。
# 数量・期限の表記規則は共通フォーマッタ（QuantityLabel / ExpiryLabel）に委譲する。
class ItemDetailPresenter
  NO_EXPIRY_LABEL = "期限なし"
  DEFAULT_CATEGORY_LABEL = Item::CATEGORY_LABELS[:other]

  # @param item [Item]
  # @param today [Date] 期限計算の基準日
  def initialize(item, today: Date.current)
    @item = item
    @today = today
  end

  def id
    item.id
  end

  def name
    item.name
  end

  # "飲料" など。未知の値は「その他」
  def category_label
    Item::CATEGORY_LABELS.fetch(item.category&.to_sym, DEFAULT_CATEGORY_LABEL)
  end

  # 全在庫の合計 + 単位（例: "1 1/4本"）
  def total_quantity_label
    QuantityLabel.call(item.total_quantity, item.unit, fractions: true)
  end

  # 最も近い期限のラベル。期限付きの在庫が無ければ "期限なし"
  def expiry_label
    ExpiryLabel.text(days_until_earliest_expiry) || NO_EXPIRY_LABEL
  end

  # :danger / :warning / :normal。期限付きの在庫が無ければ nil
  def expiry_tone
    ExpiryLabel.tone(days_until_earliest_expiry)
  end

  def low_stock?
    item.low_stock?
  end

  # 内訳の行。期限の近い順、期限なしは最後（同順位は場所名 → stock id）
  # @return [Array<BreakdownRow>]
  def breakdown_rows
    @breakdown_rows ||= item.stocks
                            .map { |stock| BreakdownRow.from(stock, unit: item.unit, today:) }
                            .sort_by { |row| [row.expires_on ? 0 : 1, row.expires_on || Date.new, row.location_name, row.stock_id.to_i] }
  end

  private

  attr_reader :item, :today

  def days_until_earliest_expiry
    ExpiryLabel.days_until(item.earliest_expires_on, today:)
  end
end
