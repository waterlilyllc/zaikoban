class ShoppingListItem < ApplicationRecord
  belongs_to :item, optional: true

  include NormalizesName

  before_validation :fill_name_from_item

  validates :name, presence: true
  validates :quantity, numericality: { greater_than: 0 }, allow_nil: true
  # DB の部分一意インデックス（purchased_at IS NULL）と同条件
  validates :item_id, uniqueness: { conditions: -> { where(purchased_at: nil) } },
                      allow_nil: true, unless: :purchased?

  scope :unpurchased, -> { where(purchased_at: nil).order(:created_at, :id) }
  scope :purchased, -> { where.not(purchased_at: nil).order(purchased_at: :desc, id: :desc) }

  # 未購入の買い物リスト項目を持つ品目の id（TICKET-017）。
  # 画面ごとの「買い物リストに追加済み」判定はここに集約し、品目数に依らず 1 クエリで求める。
  #
  # @param item_ids [Array<Integer, nil>] nil（DB に無い品目）は無視する
  # @return [Set<Integer>] 空の入力では問い合わせない
  def self.unpurchased_item_ids(item_ids)
    ids = item_ids.compact.uniq
    return Set.new if ids.empty?

    where(purchased_at: nil, item_id: ids).distinct.pluck(:item_id).to_set
  end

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
