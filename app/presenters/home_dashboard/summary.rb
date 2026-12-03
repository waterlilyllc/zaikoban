class HomeDashboard
  # サマリー領域の 4 件数。カードの件数ではなく、各条件に当てはまる総件数を持つ。
  Summary = Data.define(:in_stock_count, :expiring_count, :restock_count, :unstored_count)
end
