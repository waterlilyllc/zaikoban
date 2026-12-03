# 備蓄一覧の状態による絞り込み（TICKET-019）。filter パラメータの約束は
# .kiro/specs/home-navigation/design.md（Query Parameter Contract）を参照。
#
#   filter = StockFilter.new(params[:filter])
#   filter.call(StockSearch.new(params[:q]).call(Stock.includes(...).by_expiry))
#
# - expiring: 期限切れ〜残り ExpiryLabel::WARNING_DAYS 日（期限なしは除く）
# - restock : 補充が必要な品目（StockStatus.needs_restock? / Item#low_stock? と同じ条件）の在庫
# - unstored: 場所も箱も未設定の在庫（しまい待ち）
# 未知の値・空・文字列以外は絞り込みなし。渡された relation の並び順・includes を維持する。
class StockFilter
  LABELS = {
    "expiring" => "期限が近いもの",
    "restock" => "補充が必要なもの",
    "unstored" => "しまい待ち"
  }.freeze

  # @return [String, nil] 既知の filter キー
  attr_reader :key

  # @param raw [Object] 通常は params[:filter]
  # @param today [Date] expiring の基準日
  def initialize(raw, today: Date.current)
    @key = raw if raw.is_a?(String) && LABELS.key?(raw)
    @today = today
  end

  def active?
    !key.nil?
  end

  # @return [String, nil]
  def label
    LABELS[key]
  end

  # @param relation [ActiveRecord::Relation<Stock>]
  # @return [ActiveRecord::Relation<Stock>]
  def call(relation = Stock.all)
    case key
    when "expiring" then relation.merge(Stock.expiring_within(ExpiryLabel::WARNING_DAYS, today: @today))
    when "restock" then relation.where(item_id: restock_item_ids)
    when "unstored" then relation.where(location_id: nil, box_id: nil)
    else relation
    end
  end

  private

  # 在庫合計が 0、または補充目安以下の品目 ID（StockStatus.level が :out / :low）のサブクエリ
  def restock_item_ids
    Item.left_joins(:stocks)
        .group(Item.arel_table[:id])
        .having("COALESCE(SUM(stocks.quantity), 0) <= 0 OR " \
                "(items.low_stock_threshold IS NOT NULL AND COALESCE(SUM(stocks.quantity), 0) <= items.low_stock_threshold)")
        .select(Item.arel_table[:id])
  end
end
