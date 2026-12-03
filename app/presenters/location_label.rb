# 収納場所まわりの表示文言（ホーム / 備蓄一覧 / アイテム詳細で共有）。
#
#   LocationLabel.name(stock) # => "納戸 / 防災ボックス" / "冷蔵庫" / "場所未設定"
#   LocationLabel.icon(stock) # => 場所のアイコン名、無ければ "location_on"
module LocationLabel
  # 収納場所が無い在庫の表示文言
  UNSET = "場所未設定".freeze
  # 場所と箱の区切り
  SEPARATOR = " / ".freeze
  # 場所にアイコンが無いときのアイコン
  DEFAULT_ICON = "location_on".freeze

  module_function

  # @param stock [Stock] location / box（と box.location）を読み込み済みであること
  # @return [String]
  def name(stock)
    names = [location_of(stock)&.name, stock.box&.name].compact_blank
    names.any? ? names.join(SEPARATOR) : UNSET
  end

  # @param stock [Stock]
  # @return [String] Material Symbols のアイコン名
  def icon(stock)
    location_of(stock)&.icon.presence || DEFAULT_ICON
  end

  # 在庫の場所。未保存の Stock では before_validation による場所補完が走らないため、箱の所属場所も見る
  # （内訳のまとめ ItemBreakdown もこの規則で場所を決める）
  # @param stock [Stock]
  # @return [Location, nil]
  def location_of(stock)
    stock.location || stock.box&.location
  end
end
