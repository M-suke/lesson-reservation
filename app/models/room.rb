class Room < ApplicationRecord
  belongs_to :school
  normalizes :name, with: ->(name) { name.strip }
  validates :name, presence: true, length: { maximum: 255 }, uniqueness: { scope: :school_id }
end
