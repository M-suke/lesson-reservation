class SchoolsController < ApplicationController
  before_action :require_login, :require_teacher, :set_school, only: [ :show, :edit, :update ]

  def show
  end

  def edit
  end

  def update
    if @school.update(school_params)
      redirect_to school_path(@school), status: :see_other, notice: "教室設定を変更しました。"
    else
      render :edit, status: :unprocessable_content
    end
  end

  def new
    @school = School.new(weekly_limit: 2, reservation_day: 3, reservation_time: "20:00")
    @teacher = @school.users.build(role: :teacher)
  end

  def create
    @school = School.new(school_params)
    @teacher = @school.users.build(params.expect(teacher: [ :name, :email, :password, :password_confirmation ]))
    @teacher.role = :teacher

    if @school.save
      redirect_to root_path, notice: "スクールを開設し、先生として登録しました。"
    else
      flash.now[:alert] = "登録できませんでした。入力内容をご確認ください。"
      render :new, status: :unprocessable_content
    end
  end

  private

  def set_school
    return head :not_found unless params[:id] == @current_user.school_id.to_s

    @school = current_school
  end

  def school_params
    params.expect(school: [ :name, :weekly_limit, :reservation_day, :reservation_time ])
  end
end
