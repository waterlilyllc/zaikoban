class Box < ApplicationRecord
  belongs_to :location
  has_many :stocks, dependent: :restrict_with_error

  normalizes :name, with: ->(name) { name.gsub(/\A[[:space:]]+|[[:space:]]+\z/, "") }

  validates :name, presence: true, uniqueness: { scope: :location_id }

  scope :ordered, -> { order(:name) }
end
