class ShoppingListItem < ApplicationRecord
  belongs_to :item, optional: true

  normalizes :name, with: ->(name) { name.gsub(/\A[[:space:]]+|[[:space:]]+\z/, "") }

  before_validation :fill_name_from_item

  validates :name, presence: true
  validates :quantity, numericality: { greater_than: 0 }, allow_nil: true
  # DB の部分一意インデックス（purchased_at IS NULL）と同条件
  validates :item_id, uniqueness: { conditions: -> { where(purchased_at: nil) } },
                      allow_nil: true, unless: :purchased?

  scope :unpurchased, -> { where(purchased_at: nil).order(:created_at, :id) }
  scope :purchased, -> { where.not(purchased_at: nil).order(purchased_at: :desc, id: :desc) }

  def purchased?
    purchased_at.present?
  end

  def mark_purchased!(at: Time.current)
    update!(purchased_at: at)
  end

  def mark_unpurchased!
    update!(purchased_at: nil)
  end

  private

  def fill_name_from_item
    self.name = item.name if name.blank? && item
  end
end
