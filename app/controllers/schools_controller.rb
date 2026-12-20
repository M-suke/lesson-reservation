class SchoolsController < ApplicationController
  before_action :require_login, only: :show
  before_action :require_teacher, only: :show

  def show
    return head :not_found unless params[:id] == @current_user.school_id.to_s

    @school = current_school
  end

  def new
    @school = School.new(weekly_limit: 2, reservation_day: 3, reservation_time: "20:00")
    @teacher = @school.users.build(role: :teacher)
  end

  def create
    @school = School.new(params.expect(school: [ :name, :weekly_limit, :reservation_day, :reservation_time ]))
    @teacher = @school.users.build(params.expect(teacher: [ :name, :email, :password, :password_confirmation ]))
    @teacher.role = :teacher

    if @school.save
      redirect_to root_path, notice: "スクールを開設し、先生として登録しました。"
    else
      flash.now[:alert] = "登録できませんでした。入力内容をご確認ください。"
      render :new, status: :unprocessable_content
    end
  end
end
