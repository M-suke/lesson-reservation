class ReservationBooking
  def initialize(student, lesson)
    @student = student
    @lesson = lesson
  end

  def call
    # キャンセルと同じ順にロックし、待機後の状態で予約可否を判断する。
    student.with_lock do
      lesson.lock!
      next :closed unless lesson.reception_status == :open
      next :duplicate if lesson.reservations.exists?(student_id: student.id)
      next :full if lesson.reservations.count >= lesson.capacity
      next :limit if weekly_limit_reached?

      Reservation.create!(student: student, lesson: lesson)
      :booked
    end
  rescue ActiveRecord::RecordNotUnique
    :duplicate
  end

  private

  attr_reader :student, :lesson

  def weekly_limit_reached?
    week = lesson.weekly_schedule
    student.reservations.where(lesson_id: week.lessons.select(:id)).count >= week.school.weekly_limit
  end
end
