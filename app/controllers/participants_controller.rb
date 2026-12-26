class ParticipantsController < ApplicationController
  before_action :require_login, :require_teacher

  def index
    @today = Time.current.in_time_zone("Tokyo")
    @lessons = Lesson.joins(:weekly_schedule)
                     .where(weekly_schedules: { school_id: current_school.id }, starts_at: @today.all_day)
                     .preload(:teacher, :room, reservations: :student)
                     .order(:starts_at, :room_id)
  end
end
