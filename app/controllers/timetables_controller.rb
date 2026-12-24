class TimetablesController < ApplicationController
  before_action :require_login, :require_member

  def index
    @weeks = published_weeks.order(:week_start_date)
  end

  def show
    @week = published_weeks.find(params[:id])
    @by_day = @week.lessons.includes(:teacher, :room).order(:starts_at).group_by do |lesson|
      lesson.starts_at.in_time_zone("Tokyo").to_date
    end
  end

  private

  def require_member
    head :forbidden unless @current_user.member?
  end

  def published_weeks
    current_school.weekly_schedules.where(published_at: ..Time.current)
  end
end
