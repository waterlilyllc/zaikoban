class Item < ApplicationRecord
  CATEGORY_LABELS = {
    food: "食品",
    daily: "日用品",
    drink: "飲料",
    disaster: "防災",
    other: "その他"
  }.freeze

  has_many :stocks, dependent: :destroy

  enum :category, CATEGORY_LABELS.keys.index_with(&:to_s), default: :other, validate: true

  normalizes :name, with: ->(name) { name.gsub(/\A[[:space:]]+|[[:space:]]+\z/, "") }

  validates :name, presence: true, uniqueness: true
  validates :low_stock_threshold, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
end
