class ReservationsController < ApplicationController
  before_action :require_login, :require_member

  ERRORS = {
    closed: "予約受付時間外です。",
    duplicate: "このレッスンはすでに予約済みです。",
    full: "満席になりました。別の枠を選んでください。",
    limit: "この週の予約上限に達しました。"
  }.freeze

  def index
    @reservations = managed_reservations.preload(:student, lesson: [ :room, :teacher ])
                                        .order("lessons.starts_at", :id)
  end

  def destroy
    reservation = managed_reservations.find(params[:id])
    if reservation.cancel
      redirect_to reservations_path, status: :see_other, notice: "#{reservation.student.name}さんの予約をキャンセルしました。"
    else
      redirect_to reservations_path, status: :see_other, alert: "開始済みまたはキャンセル済みの予約です。"
    end
  end

  def create
    return head :bad_request unless params[:lesson_id].is_a?(String)

    week = current_school.weekly_schedules.where(published_at: ..Time.current).find(params[:timetable_id])
    lesson = week.lessons.find(params[:lesson_id])
    student = @current_user.students.find(session[:student_id])
    if params[:student_id] != student.id.to_s
      return redirect_to timetable_path(week), status: :see_other, alert: "受講者を選び直して予約内容を確認してください。"
    end

    result = Reservation.book(student, lesson)
    if result == :booked
      redirect_to timetable_path(week), status: :see_other, notice: "#{student.name}さんの予約を確定しました。"
    else
      redirect_to timetable_path(week), status: :see_other, alert: ERRORS.fetch(result)
    end
  end

  private

  def require_member
    head :forbidden unless @current_user.member?
  end

  def managed_reservations
    Reservation.joins(lesson: :weekly_schedule)
               .where(student: @current_user.students, weekly_schedules: { school_id: current_school.id })
  end
end
