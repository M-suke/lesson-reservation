class Lesson < ApplicationRecord
  has_many :reservations
  belongs_to :weekly_schedule
  belongs_to :teacher, class_name: "User"
  belongs_to :room

  validates :capacity, numericality: { only_integer: true, in: 1..2_147_483_647 }
  validates :starts_at, :ends_at, presence: true
  validate :check_school, :check_times, :check_overlap

  def reception_status(now = Time.current)
    week = weekly_schedule
    return :closed if now >= starts_at
    return :waiting unless week.published_at && week.published_at <= now &&
      week.reservation_starts_at && week.reservation_starts_at <= now

    :open
  end

  private

  def check_school
    return unless weekly_schedule

    school_id = weekly_schedule.school_id
    errors.add(:teacher, :invalid) unless teacher&.teacher? && teacher.school_id == school_id
    errors.add(:room, :invalid) unless room && room.school_id == school_id
  end

  def check_times
    return unless weekly_schedule && starts_at && ends_at

    day = starts_at.in_time_zone("Tokyo").to_date
    errors.add(:starts_at, :invalid) unless weekly_schedule.days.cover?(day)
    errors.add(:ends_at, :invalid) unless ends_at > starts_at && ends_at.in_time_zone("Tokyo").to_date == day
  end

  def check_overlap
    return if errors.any? || !weekly_schedule_id

    # 同じ教室・同じ週の枠は一つの時間割に属する。終了と開始の一致は許可する。
    overlaps = Lesson.where(weekly_schedule_id: weekly_schedule_id).where.not(id: id)
                     .where("starts_at < ? AND ends_at > ?", ends_at, starts_at)
    if overlaps.exists?(teacher_id: teacher_id)
      errors.add(:base, "この時間帯は担当講師が別のレッスンを担当しています。")
    end
    if overlaps.exists?(room_id: room_id)
      errors.add(:base, "この時間帯は会場が別のレッスンで使用されています。")
    end
  end
end
