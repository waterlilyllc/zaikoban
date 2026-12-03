class HomeDashboard
  # しまい待ち（購入済み・収納場所未設定）カード 1 件分の表示データ。
  #
  # @!attribute name [String] 品名
  # @!attribute quantity [Numeric] 数量
  # @!attribute unit [String, nil] 単位
  UnstoredStock = Data.define(:name, :quantity, :unit) do
    def quantity_label
      QuantityFormat.call(quantity, unit)
    end

    # しまい待ちは定義上つねに場所未設定
    def location_label
      UNSET_LOCATION_LABEL
    end
  end
end
