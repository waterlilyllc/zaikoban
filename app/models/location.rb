class Location < ApplicationRecord
  has_many :boxes, dependent: :restrict_with_error
  has_many :stocks, dependent: :restrict_with_error

  normalizes :name, with: ->(name) { name.gsub(/\A[[:space:]]+|[[:space:]]+\z/, "") }

  validates :name, presence: true, uniqueness: true

  scope :ordered, -> { order(:name) }
end
