# 追加フォーム（TICKET-011）の入力欄の見た目とアクセシビリティ属性。
module StockFormHelper
  FIELD_CLASSES = "w-full rounded-xl border bg-surface-container-lowest px-4 py-3 text-base text-on-surface " \
                  "placeholder:text-on-surface-variant focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary"

  # @return [String] 項目エラーの要素 ID（例: "stock_quantity_error"）
  def stock_field_error_id(attribute)
    "stock_#{attribute}_error"
  end

  # 入力欄に渡す class / aria 属性。エラーがあれば aria-invalid と aria-describedby（エラー文）を付ける。
  #
  # @param registration [StockRegistration]
  # @param attribute [Symbol]
  # @param hint_id [String, nil] 補足文の要素 ID（aria-describedby に先に並べる）
  # @return [Hash]
  def stock_field_options(registration, attribute, hint_id: nil)
    invalid = registration.errors.include?(attribute)
    described_by = [hint_id, (stock_field_error_id(attribute) if invalid)].compact

    {
      class: token_list(FIELD_CLASSES, invalid ? "border-error" : "border-outline-variant"),
      aria: { invalid: (true if invalid), describedby: described_by.join(" ").presence }
    }
  end
end
