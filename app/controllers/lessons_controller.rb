class LessonsController < ApplicationController
  before_action :require_login, :require_teacher, :load_draft

  def new
    @lesson = @schedule.lessons.build
    @day = params[:day]
  end

  def create
    input = params.expect(lesson: [ :day, :start_time, :end_time, :teacher_id, :room_id, :capacity ])
    @day, @start_time, @end_time = input.values_at(:day, :start_time, :end_time)
    @lesson = @schedule.lessons.build(
      capacity: input[:capacity],
      teacher: @teachers.find_by(id: input[:teacher_id]), room: @rooms.find_by(id: input[:room_id]),
      starts_at: lesson_time(@start_time), ends_at: lesson_time(@end_time)
    )

    if @schedule.with_lock { !@schedule.published_at && @lesson.save }
      redirect_to @schedule, status: :see_other, notice: "レッスン枠を登録しました。"
    elsif @schedule.published_at
      head :forbidden
    else
      render :new, status: :unprocessable_content
    end
  end

  private

  def load_draft
    @schedule = current_school.weekly_schedules.where(published_at: nil).find(params[:weekly_schedule_id])
    @teachers = current_school.users.teacher.order(:name)
    @rooms = current_school.rooms.order(:name)
  end

  def lesson_time(clock)
    day = @schedule.days.find { |date| date.iso8601 == @day }
    return unless day && clock.to_s.match?(/\A(?:[01]\d|2[0-3]):[0-5]\d\z/)

    Time.zone.iso8601("#{day}T#{clock}:00+09:00")
  end
end
