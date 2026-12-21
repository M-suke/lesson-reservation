class InvitationRegistrationsController < ApplicationController
  before_action :load_invitation

  def new
    @user = User.new
  end

  def create
    @user = User.new(params.expect(user: [ :name, :email, :password, :password_confirmation ]))
    case @invitation.register(@user)
    when :registered
      reset_session
      redirect_to new_session_path, status: :see_other, notice: "登録しました。教室を選んでログインしてください。"
    when :unavailable
      unavailable
    when :invalid
      render :new, status: :unprocessable_content
    end
  rescue ActiveRecord::RecordNotUnique
    @user.errors.add(:email, :taken)
    render :new, status: :unprocessable_content
  end

  private

  def load_invitation
    no_store
    response.set_header("Referrer-Policy", "same-origin")
    @token = params[:token].to_s
    @invitation = Invitation.find_by(token_digest: Digest::SHA256.hexdigest(@token))
    unavailable unless @invitation&.usable?
  end

  def unavailable
    render plain: "この招待URLは無効、期限切れ、または使用済みです。先生に再発行を依頼してください。", status: :gone
  end
end
