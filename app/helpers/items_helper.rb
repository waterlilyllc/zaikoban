module ItemsHelper
  # 詳細画面の品目単位のアクションボタン（items/_actions）。key は data-item-action の値。
  #   add_to_shopping_list → TICKET-017（買い物リスト連携）
  # 使う・補充は在庫（Stock）単位の操作なので、内訳の在庫行（items/_breakdown_stock）に置く（TICKET-010）。
  ITEM_ACTIONS = [
    { key: "add_to_shopping_list", label: "買い物に追加", icon: "add_shopping_cart" }
  ].freeze

  # 内訳の在庫行の操作（items/_breakdown_stock）。key は data-stock-action の値。
  STOCK_ACTIONS = [
    { key: "use", label: "使う", icon: "remove", path: :stock_consumption_path },
    { key: "restock", label: "補充", icon: "add", path: :stock_replenishment_path }
  ].freeze

  # 在庫行の操作ボタンのアクセシブルな名前（見えているラベルで始める）
  # @param label [String] "使う" / "補充"
  # @param entry [ItemBreakdown::StockEntry]
  # @return [String] 例: "使う：牛乳（冷蔵庫、1/4本）"
  def stock_action_label(label, entry)
    "#{label}：#{entry.item_name}（#{entry.place_name}、#{entry.quantity_label}）"
  end

  # ホームのカードの遷移先。保存済みの Item を指す id があれば詳細、無ければ
  # （デモデータなど）備蓄一覧にする。存在しない詳細へは遷移させない。
  #
  # @param item_id [Integer, nil]
  # @return [String]
  def item_or_stocks_path(item_id)
    item_id ? item_path(item_id) : stocks_path
  end
end
