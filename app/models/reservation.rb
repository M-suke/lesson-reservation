class Reservation < ApplicationRecord
  belongs_to :student
  belongs_to :lesson

  validate :same_school

  def self.book(student, lesson)
    # 受講者の週上限と枠の定員を、常に同じ順序でロックしてから確認する。
    student.with_lock do
      lesson.lock!
      week = lesson.weekly_schedule
      next :closed unless lesson.reception_status == :open
      next :duplicate if lesson.reservations.exists?(student_id: student.id)
      next :full if lesson.reservations.count >= lesson.capacity
      next :limit if student.reservations.where(lesson_id: week.lessons.select(:id)).count >= week.school.weekly_limit

      create!(student: student, lesson: lesson)
      :booked
    end
  rescue ActiveRecord::RecordNotUnique
    :duplicate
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
