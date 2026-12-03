# 在庫の追加後に品目詳細へ出す完了バナー（TICKET-014）の表示データ。
#
# StocksController#create が flash[:stock_registered] に登録した在庫の場所名・箱名を入れ、
# ItemsController#show がここで受け取る（flash なので、追加直後の 1 回だけ表示される）。
# flash はセッションの Cookie を通るため、Hash 以外・文字列以外の値・想定外のキーは捨てる。
class RegistrationFollowUp < Data.define(:location_name, :box_name)
  KEYS = %i[location_name box_name].freeze

  # @param value [Object] flash[:stock_registered]
  # @return [RegistrationFollowUp, nil] Hash でなければ nil（バナーを出さない）
  def self.from_flash(value)
    return unless value.is_a?(Hash)

    values = value.to_h.transform_keys(&:to_s)
    new(**KEYS.index_with { |key| values[key.to_s].then { |v| v if v.is_a?(String) && v.present? } })
  end

  # @return [Hash{Symbol=>String}] 追加フォームの入力済みの値（空は除く）
  def prefill
    to_h.compact
  end

  # @return [String, nil] "押し入れ / 防災ボックス"（場所も箱も無ければ nil）
  def place_label
    prefill.values.join(" / ").presence
  end
end
