class Student < ApplicationRecord
  has_many :reservations
  belongs_to :user
  normalizes :name, with: ->(name) { name.strip }
  validates :name, presence: true, length: { maximum: 255 }
end
