# frozen_string_literal: true

# デモ・開発用 seed データのローダー（TICKET-022）。
# db/seeds.rb から呼ばれる。
class DemoSeed
  ALLOW_ENV = "ALLOW_DEMO_SEED"

  class ProductionNotAllowed < StandardError; end

  # 投入後の各モデルの総件数（seed 定義外のレコードも含む）
  Result = Data.define(:locations, :boxes, :items, :stocks, :shopping_list_items) do
    def summary
      "場所 #{locations} / 箱 #{boxes} / アイテム #{items} / 在庫 #{stocks} / 買い物リスト #{shopping_list_items}"
    end
  end

  # 場所名 => Material Symbols のアイコン名
  LOCATIONS = {
    "冷蔵庫" => "kitchen",
    "パントリー" => "shelves",
    "洗面所" => "wash",
    "押し入れ" => "door_sliding"
  }.freeze

  # 場所名 => 箱名の一覧
  BOXES = {
    "パントリー" => %w[食品ストック箱 飲料ケース],
    "洗面所" => %w[洗剤ストック],
    "押し入れ" => %w[防災ボックス]
  }.freeze

  # stocks の expires_in は実行日からの日数（負は期限切れ、nil は期限なし）。
  # 在庫は (item, location, box) で一意になるよう定義する（冪等化キー）。
  ITEMS = [
    # FIX UI のサンプルカード: 牛乳 / 冷蔵庫 / 1/4 残り / 残り2日
    { name: "牛乳", category: "drink", unit: "本", low_stock_threshold: 1,
      stocks: [{ location: "冷蔵庫", quantity: 0.25, expires_in: 2 }] },
    { name: "卵", category: "food", unit: "個", low_stock_threshold: 4,
      stocks: [{ location: "冷蔵庫", quantity: 6, expires_in: 6 }] },
    { name: "ヨーグルト", category: "food", unit: "個", low_stock_threshold: nil,
      stocks: [{ location: "冷蔵庫", quantity: 2, expires_in: -1 }] },
    { name: "お米", category: "food", unit: "kg", low_stock_threshold: 2,
      stocks: [{ location: "パントリー", box: "食品ストック箱", quantity: 5, expires_in: 180 }] },
    { name: "パスタ", category: "food", unit: "袋", low_stock_threshold: 1,
      stocks: [{ location: "パントリー", box: "食品ストック箱", quantity: 3, expires_in: 365 }] },
    { name: "麦茶パック", category: "drink", unit: "袋", low_stock_threshold: nil,
      stocks: [{ location: "パントリー", box: "飲料ケース", quantity: 1, expires_in: 7 }] },
    { name: "保存水 2L", category: "disaster", unit: "本", low_stock_threshold: 6,
      stocks: [
        { location: "押し入れ", box: "防災ボックス", quantity: 12, expires_in: 900 },
        { location: "パントリー", box: "飲料ケース", quantity: 4, expires_in: 200 }
      ] },
    { name: "サバ缶", category: "disaster", unit: "缶", low_stock_threshold: 3,
      stocks: [{ location: "押し入れ", box: "防災ボックス", quantity: 2, expires_in: 700 }] },
    { name: "単三電池", category: "disaster", unit: "本", low_stock_threshold: 4,
      stocks: [{ location: "押し入れ", box: "防災ボックス", quantity: 8, expires_in: nil }] },
    { name: "トイレットペーパー", category: "daily", unit: "ロール", low_stock_threshold: 4,
      stocks: [{ location: "洗面所", quantity: 0, expires_in: nil }] },
    { name: "ティッシュペーパー", category: "daily", unit: "箱", low_stock_threshold: 2,
      stocks: [{ location: "押し入れ", quantity: 5, expires_in: nil }] },
    { name: "食器用洗剤", category: "daily", unit: "本", low_stock_threshold: 1,
      stocks: [{ location: "洗面所", box: "洗剤ストック", quantity: 0.5, expires_in: nil }] }
  ].freeze

  # item は紐づける Item 名（nil は紐づけなし）。purchased_days_ago が nil なら未購入。
  # 購入日時は「実行日の N 日前の 18:00」とし、同日中の再実行で値が変わらないようにする。
  SHOPPING_LIST_ITEMS = [
    { name: "トイレットペーパー", item: "トイレットペーパー", quantity: 1, purchased_days_ago: nil },
    { name: "牛乳", item: "牛乳", quantity: 2, purchased_days_ago: nil },
    { name: "キッチンペーパー", item: nil, quantity: nil, purchased_days_ago: nil },
    { name: "卵", item: "卵", quantity: 1, purchased_days_ago: 1 }
  ].freeze

  PURCHASED_HOUR = 18

  def self.call(**options)
    new(**options).call
  end

  def initialize(today: Date.current, env: Rails.env, allow: ENV[ALLOW_ENV])
    @today = today
    @env = env
    @allow = allow
  end

  def call
    guard!

    # 各レコードは自然キーで find_or_initialize_by し、定義値で上書きする（冪等）。
    ApplicationRecord.transaction do
      seed_locations_and_boxes
      seed_items_and_stocks
      SHOPPING_LIST_ITEMS.each { |definition| upsert_shopping_list_item(definition) }
    end

    Result.new(locations: Location.count, boxes: Box.count, items: Item.count,
               stocks: Stock.count, shopping_list_items: ShoppingListItem.count)
  end

  private

  def seed_locations_and_boxes
    @locations = LOCATIONS.to_h do |name, icon|
      location = Location.find_or_initialize_by(name: name)
      location.update!(icon: icon)
      [name, location]
    end

    BOXES.each do |location_name, box_names|
      box_names.each { |name| Box.find_or_create_by!(location: @locations.fetch(location_name), name: name) }
    end
  end

  def seed_items_and_stocks
    ITEMS.each do |definition|
      item = Item.find_or_initialize_by(name: definition[:name])
      item.update!(definition.except(:name, :stocks))
      definition[:stocks].each { |stock| upsert_stock(item, stock) }
    end
  end

  def upsert_stock(item, definition)
    location = @locations.fetch(definition[:location])
    box = definition[:box] && Box.find_by!(location: location, name: definition[:box])
    expires_on = definition[:expires_in] && @today + definition[:expires_in]

    Stock.find_or_initialize_by(item: item, location: location, box: box)
         .update!(quantity: definition[:quantity], expires_on: expires_on)
  end

  def upsert_shopping_list_item(definition)
    item = definition[:item] && Item.find_by!(name: definition[:item])
    purchased_at = definition[:purchased_days_ago] &&
                   (@today - definition[:purchased_days_ago]).in_time_zone.change(hour: PURCHASED_HOUR)

    ShoppingListItem.find_or_initialize_by(name: definition[:name], item: item)
                    .update!(quantity: definition[:quantity], purchased_at: purchased_at)
  end

  def guard!
    return unless @env.production?
    return if @allow == "1"

    raise ProductionNotAllowed,
          "production 環境ではデモデータを投入しません。投入する場合は #{ALLOW_ENV}=1 bin/rails db:seed を実行してください。"
  end
end
