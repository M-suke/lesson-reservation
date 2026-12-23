class LessonsController < ApplicationController
  before_action :require_login, :require_teacher, :load_draft
  before_action :load_lesson, only: [ :edit, :update, :destroy ]

  def new
    @lesson = @schedule.lessons.build
    @day = params[:day]
  end

  def create
    @lesson = @schedule.lessons.build
    save_lesson(:new, "レッスン枠を登録しました。")
  end

  def edit
    start = @lesson.starts_at.in_time_zone("Tokyo")
    @day = start.to_date.iso8601
    @start_time = start.strftime("%H:%M")
    @end_time = @lesson.ends_at.in_time_zone("Tokyo").strftime("%H:%M")
  end

  def update
    save_lesson(:edit, "レッスン枠を変更しました。")
  end

  def destroy
    deleted = @schedule.with_lock do
      next false if @schedule.published_at

      @lesson.with_lock do
        next false unless params[:version] == @lesson.updated_at.iso8601(6)

        @lesson.destroy!
      end
    end

    if deleted
      redirect_to @schedule, status: :see_other, notice: "レッスン枠を削除しました。"
    else
      redirect_to @schedule, status: :see_other, alert: "時間割が更新されたため削除できませんでした。内容を確認してください。"
    end
  end

  private

  def load_lesson
    @lesson = @schedule.lessons.find(params[:id])
  end

  def save_lesson(form, notice)
    input = params.expect(lesson: [ :day, :start_time, :end_time, :teacher_id, :room_id, :capacity ])
    @day, @start_time, @end_time = input.values_at(:day, :start_time, :end_time)
    @lesson.assign_attributes(
      capacity: input[:capacity],
      teacher: @teachers.find_by(id: input[:teacher_id]), room: @rooms.find_by(id: input[:room_id]),
      starts_at: lesson_time(@start_time), ends_at: lesson_time(@end_time)
    )

    if @schedule.with_lock { !@schedule.published_at && @lesson.save }
      redirect_to @schedule, status: :see_other, notice: notice
    elsif @schedule.published_at
      head :forbidden
    else
      render form, status: :unprocessable_content
    end
  end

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
