class Reservation < ApplicationRecord
  belongs_to :student
  belongs_to :lesson

  validate :same_school

  def self.book(student, lesson)
    ReservationBooking.new(student, lesson).call
  end

  def cancel
    # 予約確定と同じ順にロックし、待機中に開始時刻を過ぎた場合も取り消さない。
    student.with_lock do
      lesson.lock!
      next false if lesson.starts_at <= Time.current

      self.class.where(id: id, student_id: student_id, lesson_id: lesson_id).delete_all == 1
    end
  end

  private

  def same_school
    return unless student && lesson

    errors.add(:student, :invalid) unless student.user.school_id == lesson.weekly_schedule.school_id
  end
end
