# 備蓄の追加フォーム（TICKET-011 / TICKET-013）のフォームオブジェクト。
#
# 品目名から Item を、場所名・箱名から Location / Box を探し（無ければ作り）、Stock を 1 件登録する。
# 場所 → 箱 → 品目 → 在庫の順に 1 つのトランザクションで作成し、在庫の作成に失敗したら
# 新しく作った場所・箱・品目も残さない。名前の一意制約違反（同時登録）は 1 回だけ探し直す。
#
#   registration = StockRegistration.new(params.require(:stock).permit(...))
#   registration.save # => true / false
#   registration.item / registration.stock / registration.created_summary
#
# 場所・箱の規則:
# - 場所名あり: 正規化した名前で探し、無ければ作る
# - 場所名あり + 箱名あり: その場所の中で箱を探し、無ければその場所に作る
# - 箱名だけ: 同名の箱がちょうど 1 つならそれ（とその場所）を使う。
#             0 件・複数件は所属先を推測しないためエラー（場所の入力を求める）
#
# 入力値は文字列のまま受け取り、ここで検証・変換する（量は全角を半角に正規化 → BigDecimal、期限 → Date）。
# エラーメッセージは日本語の完結した文で持つ（view は message を表示する。full_message も項目名を前置しない
# 書式にしている: config/locales/ja.yml の activemodel.errors.models.stock.format）。
# 既存 Item のカテゴリ・目安は変更しない。単位は既存 Item に未設定のときだけ補完する。
class StockRegistration
  include ActiveModel::Model
  include ActiveModel::Attributes

  NAME_MAX = 100
  UNIT_MAX = 10
  PLACE_NAME_MAX = 50
  QUANTITY_LIMIT = 100_000_000 # decimal(10,2) の上限未満
  QUANTITY_SCALE = 2

  attribute :name, :string
  attribute :quantity, :string
  attribute :unit, :string
  attribute :expires_on, :string
  attribute :location_name, :string
  attribute :box_name, :string

  validate :validate_name
  validate :validate_quantity
  validate :validate_unit
  validate :validate_expires_on
  validate :validate_location_and_box

  # 保存後に参照できる
  attr_reader :item, :stock, :location, :box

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

  # 全角の数字・ピリオド・マイナスは半角に正規化する（例: "２．５" → 2.5）
  # @return [BigDecimal, nil] 数値として解釈できなければ nil
  def quantity_value
    BigDecimal(normalized_quantity, exception: false)
  end

  # @return [Date, nil] 空・不正な日付なら nil
  def expires_on_value
    Date.iso8601(strip(expires_on))
  rescue Date::Error
    nil
  end

  # @return [Boolean] 保存で場所を新しく作ったか
  def created_location?
    @created.to_a.include?(:location)
  end

  # @return [Boolean] 保存で箱を新しく作ったか
  def created_box?
    @created.to_a.include?(:box)
  end

  # 新しく作った場所・箱の説明（notice に添える）。無ければ nil
  # @return [String, nil] 例: "新しい場所「物置」・箱「棚A」を追加"
  def created_summary
    parts = []
    parts << "場所「#{location.name}」" if created_location?
    parts << "箱「#{box.name}」" if created_box?
    "新しい#{parts.join("・")}を追加" if parts.any?
  end

  # @return [Boolean] 登録できたら true
  def save
    return false unless valid?

    @created = []
    ActiveRecord::Base.transaction do
      @location = resolve_location
      @box = resolve_box
      @item = find_or_create_item
      @stock = @item.stocks.create!(stock_attributes)
    end
    true
  rescue ActiveRecord::RecordInvalid => e
    copy_errors(e.record)
    @item = @stock = @location = @box = nil
    @created = []
    false
  end

  private

  def strip(value)
    value.to_s.gsub(NormalizesName::SURROUNDING_SPACES, "")
  end

  def normalized_quantity
    strip(quantity.to_s.unicode_normalize(:nfkc))
  end

  def unit_value
    strip(unit).presence
  end

  def location_name_value
    strip(location_name).presence
  end

  def box_name_value
    strip(box_name).presence
  end

  # 箱名だけが入力されたときの候補（検証と保存で共有）
  def boxes_named_without_location
    @boxes_named_without_location ||= Box.where(name: box_name_value).limit(2).to_a
  end

  def stock_attributes
    { quantity: quantity_value, expires_on: expires_on_value, location:, box: }
  end

  def resolve_location
    return nil unless location_name_value

    find_or_create_with_retry(Location, :location, name: location_name_value)
  end

  def resolve_box
    return nil unless box_name_value
    return boxes_named_without_location.sole unless location

    find_or_create_with_retry(Box, :box, location:, name: box_name_value)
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

  # 名前の一意制約違反（同時登録）は 1 回だけ探し直す。作成したら kind を記録する
  def find_or_create_with_retry(model, kind, **attrs)
    existing = model.find_by(attrs)
    return existing if existing

    record = model.create!(**attrs)
    @created << kind
    record
  rescue ActiveRecord::RecordNotUnique
    model.find_by!(attrs)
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
    if normalized_quantity.empty?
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
    if strip(location_name).length > PLACE_NAME_MAX
      errors.add(:location_name, :too_long, message: "場所は#{PLACE_NAME_MAX}文字以内で入力してください")
    end

    if strip(box_name).length > PLACE_NAME_MAX
      errors.add(:box_name, :too_long, message: "箱は#{PLACE_NAME_MAX}文字以内で入力してください")
    elsif box_name_value && !location_name_value
      case boxes_named_without_location.size
      when 0 then errors.add(:box_name, :invalid, message: "新しい箱を作るときは場所も入力してください")
      when 1 then nil
      else errors.add(:box_name, :invalid, message: "同じ名前の箱が複数の場所にあります。場所も入力してください")
      end
    end
  end

  # モデル側の検証エラーをフォームの項目へ写す（対応の無い属性は :base）。
  # フォームのメッセージは完結した文なので、写した先の項目名（例: 「場所」）を付けた文にする。
  # 例: Location の name の taken → location_name に「場所はすでに存在します」
  ERROR_ATTRIBUTE_MAPS = {
    "Location" => { name: :location_name },
    "Box" => { name: :box_name },
    "Item" => { name: :name, unit: :unit },
    "Stock" => { quantity: :quantity, expires_on: :expires_on, location: :location_name, box: :box_name }
  }.freeze
  private_constant :ERROR_ATTRIBUTE_MAPS

  def copy_errors(record)
    attribute_map = ERROR_ATTRIBUTE_MAPS.fetch(record.class.name, {})
    record.errors.each do |error|
      attribute = attribute_map.fetch(error.attribute, :base)
      errors.add(attribute, :invalid, message: copied_message(attribute, error))
    end
  end

  # @param attribute [Symbol] 写した先のフォームの項目
  # @param error [ActiveModel::Error] モデル側のエラー
  # @return [String] 項目名付きの文。:base はモデル側の full_message のまま
  def copied_message(attribute, error)
    return error.full_message if attribute == :base

    I18n.t(:"errors.format", attribute: self.class.human_attribute_name(attribute), message: error.message)
  end
end
