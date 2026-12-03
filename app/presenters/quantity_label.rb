# 数量と単位を表示用の文字列にする共通フォーマッタ（ホーム / 備蓄一覧で共有）。
#
#   QuantityLabel.call(2.0, "ロール")                         # => "2ロール"
#   QuantityLabel.call(BigDecimal("1.50"), "kg")              # => "1.5kg"
#   QuantityLabel.call(BigDecimal("0.25"), nil, fractions: true) # => "1/4"
#   QuantityLabel.call(BigDecimal("1.5"), "本", fractions: true) # => "1 1/2本"
module QuantityLabel
  # fractions: true で分数表記にする端数。quantity は decimal(10,2) のため
  # 1/3・2/3 は 0.33・0.67 に丸められて保存される。
  FRACTIONS = {
    BigDecimal("0.25") => "1/4",
    BigDecimal("0.33") => "1/3",
    BigDecimal("0.5") => "1/2",
    BigDecimal("0.67") => "2/3",
    BigDecimal("0.75") => "3/4"
  }.freeze

  module_function

  # @param quantity [Numeric, nil] nil は 0 として扱う
  # @param unit [String, nil] 空なら付けない
  # @param fractions [Boolean] true なら 1/4・1/3・1/2・2/3・3/4 の端数を（帯）分数で表す
  # @return [String]
  def call(quantity, unit, fractions: false)
    decimal = quantity.nil? ? BigDecimal("0") : BigDecimal(quantity.to_s)
    "#{format_number(decimal, fractions:)}#{unit.presence}"
  end

  def format_number(decimal, fractions:)
    return decimal.to_i.to_s if decimal.frac.zero?

    whole = decimal.floor
    fraction = fractions && FRACTIONS[decimal - whole]
    return decimal.to_s("F") unless fraction

    whole.zero? ? fraction : "#{whole} #{fraction}"
  end
  private_class_method :format_number
end
