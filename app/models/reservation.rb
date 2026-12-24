class Reservation < ApplicationRecord
  belongs_to :student
  belongs_to :lesson

  validate :same_school

  private

  def same_school
    return unless student && lesson

    errors.add(:student, :invalid) unless student.user.school_id == lesson.weekly_schedule.school_id
  end
end
