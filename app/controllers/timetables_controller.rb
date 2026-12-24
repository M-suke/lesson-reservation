class TimetablesController < ApplicationController
  before_action :require_login, :require_member

  def index
    @weeks = published_weeks.order(:week_start_date)
  end

  def show
    @week = published_weeks.find(params[:id])
    @student = @current_user.students.find_by(id: session[:student_id])
    load_availability
    @by_day = @week.lessons.includes(:teacher, :room).order(:starts_at).group_by do |lesson|
      lesson.starts_at.in_time_zone("Tokyo").to_date
    end
  end

  def preview
    @week = published_weeks.find(params[:timetable_id])
    @lesson = @week.lessons.find(params[:lesson_id])
    return head :forbidden unless @lesson.reception_status == :open

    @student = @current_user.students.find(session[:student_id])
    load_availability
    unless @remaining.positive? && !@booked.include?(@lesson.id) && @counts.fetch(@lesson.id, 0) < @lesson.capacity
      redirect_to timetable_path(@week), status: :see_other, alert: "残席・残り回数・予約状況を確認してください。"
    end
  end

  private

  def load_availability
    reservations = Reservation.where(lesson_id: @week.lessons.select(:id))
    @counts = reservations.group(:lesson_id).count
    @booked = @student ? reservations.where(student: @student).pluck(:lesson_id) : []
    @remaining = [ current_school.weekly_limit - @booked.size, 0 ].max
  end

  def require_member
    head :forbidden unless @current_user.member?
  end

  def published_weeks
    current_school.weekly_schedules.where(published_at: ..Time.current)
  end
end
