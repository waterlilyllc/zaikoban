# 1 件の ShoppingListItem を買い物リスト画面（app/views/shopping_list_items/_item.html.erb）の
# 表示値へ変換するプレゼンタ。DB へは問い合わせず、渡された項目とロード済みの関連
# （item / item.stocks）のみから値を算出する。数量の表記規則は QuantityLabel に委譲する。
class ShoppingListItemPresenter
  PURCHASED_AT_FORMAT = "%-m/%-d %H:%M 購入".freeze

  # @param entry [ShoppingListItem]
  def initialize(entry)
    @entry = entry
  end

  def id
    entry.id
  end

  def name
    entry.name
  end

  def purchased?
    entry.purchased?
  end

  # @return [String] チェック（トグルボタン）のアクセシブルな名前。例: "牛乳 購入済み"
  #   状態に依らず一定で、購入状態は aria-pressed で伝える（ARIA のトグルボタンパターン）
  def toggle_label
    "#{name} 購入済み"
  end

  # @return [String, nil] 例: "2本"、"1/2本"。数量未設定なら nil
  def quantity_label
    return if entry.quantity.nil?

    QuantityLabel.call(entry.quantity, item&.unit, fractions: true)
  end

  def linked?
    item.present?
  end

  # @return [String, nil] 例: "在庫 1/4本"。Item に紐づかなければ nil
  def stock_label
    return unless linked?

    "在庫 #{QuantityLabel.call(item.total_quantity, item.unit, fractions: true)}"
  end

  def low_stock?
    linked? && item.low_stock?
  end

  # @return [String, nil] 例: "12/2 18:00 購入"（Time.zone 基準）。未購入なら nil
  def purchased_at_label
    entry.purchased_at&.in_time_zone&.strftime(PURCHASED_AT_FORMAT)
  end

  private

  attr_reader :entry

  def item
    entry.item
  end
end
