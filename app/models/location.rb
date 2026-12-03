class Location < ApplicationRecord
  has_many :boxes, dependent: :restrict_with_error
  has_many :stocks, dependent: :restrict_with_error

  include NormalizesName

  validates :name, presence: true, uniqueness: true

  scope :ordered, -> { order(:name) }
end
