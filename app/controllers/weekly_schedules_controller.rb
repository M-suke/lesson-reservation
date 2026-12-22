class WeeklySchedulesController < ApplicationController
  before_action :require_login, :require_teacher

  def new
    monday = Time.current.in_time_zone("Tokyo").to_date.next_week(:monday)
    @schedule = current_school.weekly_schedules.build(week_start_date: monday)
    load_drafts
  end

  def create
    @schedule = current_school.weekly_schedules.build(params.expect(weekly_schedule: [ :week_start_date ]))
    if @schedule.save
      redirect_to @schedule, status: :see_other, notice: "時間割の下書きを作成しました。"
    else
      render_form_error
    end
  rescue ActiveRecord::RecordNotUnique
    @schedule.errors.add(:week_start_date, :taken)
    render_form_error
  end

  def show
    @schedule = current_school.weekly_schedules.find(params[:id])
    @by_day = @schedule.lessons.includes(:teacher, :room).order(:starts_at).group_by do |lesson|
      lesson.starts_at.in_time_zone("Tokyo").to_date
    end
  end

  private

  def load_drafts
    @drafts = current_school.weekly_schedules.where(published_at: nil).order(week_start_date: :desc)
  end

  def render_form_error
    load_drafts
    render :new, status: :unprocessable_content
  end
end
