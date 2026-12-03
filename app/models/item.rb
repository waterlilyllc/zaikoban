class Item < ApplicationRecord
  CATEGORY_LABELS = {
    food: "食品",
    daily: "日用品",
    drink: "飲料",
    disaster: "防災",
    other: "その他"
  }.freeze

  has_many :stocks, dependent: :destroy
  has_many :shopping_list_items, dependent: :nullify

  enum :category, CATEGORY_LABELS.keys.index_with(&:to_s), default: :other, validate: true

  normalizes :name, with: ->(name) { name.gsub(/\A[[:space:]]+|[[:space:]]+\z/, "") }

  validates :name, presence: true, uniqueness: true
  validates :low_stock_threshold, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true

  # 在庫数量の合計。stocks がロード済み（includes 等）ならメモリ上で集計し N+1 を避ける。
  def total_quantity
    total = stocks.loaded? ? stocks.sum(&:quantity) : stocks.sum(:quantity)
    total.to_d
  end

  # 最も近い期限。期限付きの在庫が無ければ nil。
  def earliest_expires_on
    stocks.loaded? ? stocks.filter_map(&:expires_on).min : stocks.minimum(:expires_on)
  end

  # しきい値が設定されていれば合計量がしきい値以下、未設定なら在庫切れ（合計 0）で true。
  def low_stock?
    total_quantity <= (low_stock_threshold || 0)
  end
end
