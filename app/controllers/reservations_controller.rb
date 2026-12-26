class ReservationsController < ApplicationController
  before_action :require_login

  ERRORS = {
    closed: "予約受付時間外です。",
    duplicate: "このレッスンはすでに予約済みです。",
    full: "満席になりました。別の枠を選んでください。",
    limit: "この週の予約上限に達しました。"
  }.freeze

  def create
    return head :forbidden unless @current_user.member?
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
end
