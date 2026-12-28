class School < ApplicationRecord
  has_many :weekly_schedules
  has_many :rooms
  has_many :users, inverse_of: :school

  validates :name, presence: true, length: { maximum: 255 }
  validates :weekly_limit, numericality: { only_integer: true, in: 1..2_147_483_647 }
  validates :reservation_day, numericality: { only_integer: true, in: 0..6 }
  validates :reservation_time, presence: true

  def reservation_start_for(week_start_date)
    # 日曜は0。対象週の前の月曜から0〜6日進める。
    date = week_start_date - 7 + (reservation_day - 1) % 7
    clock = reservation_time
    Time.find_zone!("Tokyo").local(date.year, date.month, date.day, clock.hour, clock.min)
  end
end
