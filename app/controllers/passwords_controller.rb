class PasswordsController < ApplicationController
  before_action :require_login

  def update
    fields = params.expect(password: [ :current_password, :password, :password_confirmation ])
    new_password = fields[:password].to_s

    if !@current_user.authenticate(fields[:current_password].to_s)
      show_error("現在のパスワードが正しくありません。")
    elsif new_password.blank? || new_password.length < 8 || new_password.bytesize > 72
      show_error("新しいパスワードは8文字以上・72バイト以内で入力してください。")
    elsif new_password != fields[:password_confirmation]
      show_error("新しいパスワードと確認用の入力が一致しません。")
    elsif @current_user.authenticate(new_password)
      show_error("現在とは異なるパスワードを入力してください。")
    elsif @current_user.update(fields.slice(:password, :password_confirmation))
      reset_session
      redirect_to new_session_path, status: :see_other, notice: "パスワードを変更しました。新しいパスワードでログインしてください。"
    else
      show_error("パスワードを変更できませんでした。入力内容を確認してください。")
    end
  end

  private

  def show_error(message)
    flash.now[:alert] = message
    render "accounts/edit", status: :unprocessable_content
  end
end
