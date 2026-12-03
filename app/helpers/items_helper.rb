module ItemsHelper
  # 詳細画面のアクションボタン（items/_actions）。表示順どおり。
  # key は data-item-action の値で、後続チケットが動作を結び付けるための契約。
  #   use / restock          → TICKET-010（使う・補充）
  #   add_to_shopping_list   → TICKET-017（買い物リスト連携）
  ITEM_ACTIONS = [
    { key: "use", label: "使う", icon: "remove" },
    { key: "restock", label: "補充", icon: "add" },
    { key: "add_to_shopping_list", label: "買い物に追加", icon: "add_shopping_cart" }
  ].freeze

  # ホームのカードの遷移先。保存済みの Item を指す id があれば詳細、無ければ
  # （デモデータなど）備蓄一覧にする。存在しない詳細へは遷移させない。
  #
  # @param item_id [Integer, nil]
  # @return [String]
  def item_or_stocks_path(item_id)
    item_id ? item_path(item_id) : stocks_path
  end
end
