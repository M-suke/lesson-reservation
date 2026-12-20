class SessionsController < ApplicationController
  before_action :require_login, only: :destroy

  def destroy
    reset_session
    redirect_to new_session_path, status: :see_other, notice: "ログアウトしました。"
  end

  def new
    @schools = School.order(:name, :id)
  end

  def create
    credentials = params.expect(session: [ :school_id, :email, :password ])
    @school_id = credentials[:school_id].to_s
    @email = credentials[:email].to_s.strip.downcase
    if @school_id.match?(/\A[1-9]\d{0,17}\z/)
      user = User.authenticate_by(school_id: @school_id, email: @email, password: credentials[:password].to_s)
    end

    if user
      reset_session
      session[:user_id] = user.id
      redirect_to root_path, notice: "ログインしました。"
    else
      @schools = School.order(:name, :id)
      flash.now[:alert] = "教室、メールアドレス、パスワードを確認してください。"
      render :new, status: :unprocessable_content
    end
  end
end
