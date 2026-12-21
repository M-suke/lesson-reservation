class School < ApplicationRecord
  has_many :weekly_schedules
  has_many :rooms
  has_many :users, inverse_of: :school

  validates :name, presence: true, length: { maximum: 255 }
  validates :weekly_limit, numericality: { only_integer: true, in: 1..2_147_483_647 }
  validates :reservation_day, numericality: { only_integer: true, in: 0..6 }
  validates :reservation_time, presence: true
end
