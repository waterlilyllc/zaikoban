class Box < ApplicationRecord
  belongs_to :location

  normalizes :name, with: ->(name) { name.gsub(/\A[[:space:]]+|[[:space:]]+\z/, "") }

  validates :name, presence: true, uniqueness: { scope: :location_id }

  scope :ordered, -> { order(:name) }
end
