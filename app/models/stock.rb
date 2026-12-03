class Stock < ApplicationRecord
  belongs_to :item
  belongs_to :location, optional: true
  belongs_to :box, optional: true

  before_validation :fill_location_from_box

  validates :quantity, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validate :box_must_belong_to_location

  # 今日から days 日以内に期限を迎える在庫（期限切れを含み、期限なしは除く）
  scope :expiring_within, ->(days, today: Date.current) { where(expires_on: ..(today + days)) }
  # 期限の近い順（期限なしは末尾）
  scope :by_expiry, -> { order(arel_table[:expires_on].asc.nulls_last, :id) }

  private

  def fill_location_from_box
    self.location ||= box&.location
  end

  def box_must_belong_to_location
    return if box.nil? || box.location_id == location_id

    errors.add(:box, "は指定した場所に属していません")
  end
end
