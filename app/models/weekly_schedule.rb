class WeeklySchedule < ApplicationRecord
  belongs_to :school
  has_many :lessons

  validates :week_start_date, presence: true, uniqueness: { scope: :school_id }
  validate :starts_on_monday

  def days
    week_start_date..(week_start_date + 6)
  end

  def planned_start
    # 日曜は0。対象週の前の月曜から0〜6日進める。
    date = week_start_date - 7 + (school.reservation_day - 1) % 7
    clock = school.reservation_time
    Time.find_zone!("Tokyo").local(date.year, date.month, date.day, clock.hour, clock.min)
  end

  def publish!
    with_lock do
      next :published if published_at
      next :empty unless lessons.exists?

      now = Time.current
      update!(published_at: now, reservation_starts_at: [ planned_start, now ].max)
      :success
    end
  end

  private

  def starts_on_monday
    errors.add(:week_start_date, :invalid) if week_start_date && !week_start_date.monday?
  end
end
