# アイテム詳細画面（items/show）の表示値を作るプレゼンタ（TICKET-008）。
#
# item は stocks / location / box.location を事前読み込み済みで渡す
# （ItemsController#show）。読み込み済みなら、ここでは追加のクエリを出さない。
# 数量の表記は QuantityLabel、期限・在庫の状態は StockStatus（TICKET-019）に委譲する。
class ItemDetailPresenter
  NO_EXPIRY_LABEL = "期限なし"
  DEFAULT_CATEGORY_LABEL = Item::CATEGORY_LABELS[:other]

  # @param item [Item]
  # @param today [Date] 期限計算の基準日
  # @param in_shopping_list [Boolean] 未購入の買い物リスト項目があるか（TICKET-017。
  #   ItemsController が ShoppingListItem.unpurchased_item_ids で判定して渡す）
  def initialize(item, today: Date.current, in_shopping_list: false)
    @item = item
    @today = today
    @in_shopping_list = in_shopping_list
  end

  # 「買い物に追加」の代わりに「買い物リストに追加済み」を表示するか（TICKET-017）
  def in_shopping_list?
    @in_shopping_list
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

  # 最も近い期限の状態バッジ（StockStatus 共通ルール）。期限付きの在庫が無ければ nil
  # （view は NO_EXPIRY_LABEL を表示する）
  # @return [StockStatus::Badge, nil]
  def expiry_badge
    StockStatus.expiry_badge(days_until_earliest_expiry)
  end

  # 品目の在庫状態バッジ（在庫なし / 残りわずか / 十分。StockStatus 共通ルール、Item#low_stock? と一致）
  # @return [StockStatus::Badge]
  def level_badge
    StockStatus.level_badge(total: item.total_quantity, threshold: item.low_stock_threshold)
  end

  # 内訳のまとまり（場所 → 箱 → 在庫、TICKET-009）
  # @return [Array<ItemBreakdown::LocationGroup>]
  def breakdown_groups
    @breakdown_groups ||= ItemBreakdown.new(item.stocks, unit: item.unit, today:, item_name: item.name).groups
  end

  private

  attr_reader :item, :today

  def days_until_earliest_expiry
    ExpiryLabel.days_until(item.earliest_expires_on, today:)
  end
end
