class HomeDashboard
  # 期限カード 1 件分の表示データ。
  #
  # @!attribute name [String] 品名
  # @!attribute quantity [Numeric] 数量
  # @!attribute unit [String, nil] 単位
  # @!attribute location_name [String, nil] 収納場所（未設定なら nil）
  # @!attribute expires_on [Date] 期限日
  # @!attribute days_left [Integer] 基準日から期限日までの日数（期限切れは負）
  ExpiringStock = Data.define(:name, :quantity, :unit, :location_name, :expires_on, :days_left)

  class ExpiringStock
    # この日数以下なら警告色で表示する
    URGENT_DAYS = 3
    UNSET_LOCATION_LABEL = "場所未設定".freeze

    def days_left_label
      if days_left.negative?
        "期限切れ"
      elsif days_left.zero?
        "今日まで"
      else
        "残り#{days_left}日"
      end
    end

    def urgent?
      days_left <= URGENT_DAYS
    end

    def location_label
      location_name.presence || UNSET_LOCATION_LABEL
    end

    def quantity_label
      QuantityFormat.call(quantity, unit)
    end
  end
end
