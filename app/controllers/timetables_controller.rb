class TimetablesController < ApplicationController
  before_action :require_login, :require_member

  def index
    @weeks = published_weeks.order(:week_start_date)
  end

  def show
    @week = published_weeks.find(params[:id])
    @student = @current_user.students.find_by(id: session[:student_id])
    @by_day = @week.lessons.includes(:teacher, :room).order(:starts_at).group_by do |lesson|
      lesson.starts_at.in_time_zone("Tokyo").to_date
    end
  end

  def preview
    @week = published_weeks.find(params[:timetable_id])
    @lesson = @week.lessons.find(params[:lesson_id])
    return head :forbidden unless @lesson.reception_status == :open

    @student = @current_user.students.find(session[:student_id])
  end

  private

  def require_member
    head :forbidden unless @current_user.member?
  end

  def published_weeks
    current_school.weekly_schedules.where(published_at: ..Time.current)
  end
end
