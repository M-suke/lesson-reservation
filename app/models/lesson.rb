class Lesson < ApplicationRecord
  belongs_to :weekly_schedule
  belongs_to :teacher, class_name: "User"
  belongs_to :room

  validates :capacity, numericality: { only_integer: true, in: 1..2_147_483_647 }
  validates :starts_at, :ends_at, presence: true
  validate :check_school, :check_times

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
end
