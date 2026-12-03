# 備蓄の追加フォーム（TICKET-011）のフォームオブジェクト。
#
# 品目名から Item を探し（無ければ作り）、その Item に Stock を 1 件登録する。
# Item の find-or-create と Stock の作成は 1 つのトランザクションで行い、
# Stock の作成に失敗したら新しく作った Item も残さない。
#
#   registration = StockRegistration.new(params.require(:stock).permit(...))
#   registration.save # => true / false
#   registration.item / registration.stock
#
# - 入力値は文字列のまま受け取り、ここで検証・変換する（量 → BigDecimal、期限 → Date）。
# - エラーメッセージは日本語の完結した文で持つ（ロケールは en のため。view は message を表示する）。
# - 既存 Item のカテゴリ・目安は変更しない。単位は既存 Item に未設定のときだけ補完する。
class StockRegistration
  include ActiveModel::Model
  include ActiveModel::Attributes

  NAME_MAX = 100
  UNIT_MAX = 10
  QUANTITY_LIMIT = 100_000_000 # decimal(10,2) の上限未満
  QUANTITY_SCALE = 2

  attribute :name, :string
  attribute :quantity, :string
  attribute :unit, :string
  attribute :expires_on, :string
  attribute :location_id, :string
  attribute :box_id, :string

  validate :validate_name
  validate :validate_quantity
  validate :validate_unit
  validate :validate_expires_on
  validate :validate_location_and_box

  # @return [Item, nil] 保存後の品目
  attr_reader :item
  # @return [Stock, nil] 保存後の在庫
  attr_reader :stock

  # params[:stock] / POST /stocks として扱う
  def self.model_name
    ActiveModel::Name.new(self, nil, "Stock")
  end

  def persisted?
    false
  end

  # @return [String] 前後の空白（全角スペースを含む）を除いた品目名
  def normalized_name
    strip(name)
  end

  # @return [BigDecimal, nil] 数値として解釈できなければ nil
  def quantity_value
    BigDecimal(strip(quantity), exception: false)
  end

  # @return [Date, nil] 空・不正な日付なら nil
  def expires_on_value
    Date.iso8601(strip(expires_on))
  rescue Date::Error
    nil
  end

  # @return [Boolean] 登録できたら true
  def save
    return false unless valid?

    ActiveRecord::Base.transaction do
      @item = find_or_create_item
      @stock = @item.stocks.create!(stock_attributes)
    end
    true
  rescue ActiveRecord::RecordInvalid => e
    copy_errors(e.record)
    @item = @stock = nil
    false
  end

  private

  def strip(value)
    value.to_s.gsub(NormalizesName::SURROUNDING_SPACES, "")
  end

  def unit_value
    strip(unit).presence
  end

  def location
    return @location if defined?(@location)

    @location = location_id.present? ? Location.find_by(id: location_id) : nil
  end

  def box
    return @box if defined?(@box)

    @box = box_id.present? ? Box.find_by(id: box_id) : nil
  end

  def stock_attributes
    { quantity: quantity_value, expires_on: expires_on_value, location:, box: }
  end

  def find_or_create_item(retried: false)
    existing = Item.find_by(name: normalized_name)
    if existing
      existing.update!(unit: unit_value) if existing.unit.blank? && unit_value
      return existing
    end

    Item.create!(name: normalized_name, unit: unit_value)
  rescue ActiveRecord::RecordNotUnique
    raise if retried

    find_or_create_item(retried: true)
  end

  # --- 検証 ---

  def validate_name
    if normalized_name.empty?
      errors.add(:name, :blank, message: "名前を入力してください")
    elsif normalized_name.length > NAME_MAX
      errors.add(:name, :too_long, message: "名前は#{NAME_MAX}文字以内で入力してください")
    end
  end

  def validate_quantity
    value = quantity_value
    if strip(quantity).empty?
      errors.add(:quantity, :blank, message: "量を入力してください")
    elsif value.nil?
      errors.add(:quantity, :not_a_number, message: "量は数字で入力してください")
    elsif value.negative?
      errors.add(:quantity, :greater_than_or_equal_to, message: "量は0以上で入力してください")
    elsif value >= QUANTITY_LIMIT
      errors.add(:quantity, :less_than, message: "量が大きすぎます")
    elsif value.round(QUANTITY_SCALE) != value
      errors.add(:quantity, :invalid, message: "量は小数第#{QUANTITY_SCALE}位までで入力してください")
    end
  end

  def validate_unit
    return if strip(unit).length <= UNIT_MAX

    errors.add(:unit, :too_long, message: "単位は#{UNIT_MAX}文字以内で入力してください")
  end

  def validate_expires_on
    return if strip(expires_on).empty? || expires_on_value

    errors.add(:expires_on, :invalid, message: "期限は正しい日付で入力してください")
  end

  def validate_location_and_box
    errors.add(:location_id, :invalid, message: "場所が見つかりません") if location_id.present? && location.nil?
    if box_id.present? && box.nil?
      errors.add(:box_id, :invalid, message: "箱が見つかりません")
    elsif box && location && box.location_id != location.id
      errors.add(:box_id, :invalid, message: "箱は選んだ場所にあるものを選んでください")
    end
  end

  # モデル側の検証エラーをフォームの項目へ写す
  RECORD_ATTRIBUTE_MAP = { name: :name, unit: :unit, quantity: :quantity, expires_on: :expires_on, location: :location_id, box: :box_id }.freeze
  private_constant :RECORD_ATTRIBUTE_MAP

  def copy_errors(record)
    record.errors.each do |error|
      errors.add(RECORD_ATTRIBUTE_MAP.fetch(error.attribute, :base), :invalid, message: error.message)
    end
  end
end
