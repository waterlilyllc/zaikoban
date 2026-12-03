# frozen_string_literal: true

# デモ・開発用 seed データのローダー（TICKET-022）。
# db/seeds.rb から呼ばれる。
class DemoSeed
  ALLOW_ENV = "ALLOW_DEMO_SEED"

  class ProductionNotAllowed < StandardError; end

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

  ITEMS = [
    { name: "牛乳", category: "drink", unit: "本", low_stock_threshold: 1 }
  ].freeze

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

    ApplicationRecord.transaction do
      LOCATIONS.each do |name, icon|
        Location.find_or_initialize_by(name: name).update!(icon: icon)
      end
      BOXES.each do |location_name, box_names|
        location = Location.find_by!(name: location_name)
        box_names.each { |name| Box.find_or_create_by!(location: location, name: name) }
      end
      ITEMS.each { |attrs| Item.find_or_initialize_by(name: attrs[:name]).update!(attrs) }
    end
  end

  private

  def guard!
    return unless @env.production?
    return if @allow == "1"

    raise ProductionNotAllowed,
          "production 環境ではデモデータを投入しません。投入する場合は #{ALLOW_ENV}=1 bin/rails db:seed を実行してください。"
  end
end
