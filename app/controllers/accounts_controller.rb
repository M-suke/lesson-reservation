class AccountsController < ApplicationController
  before_action :require_login

  def edit
  end

  def update
    if @current_user.update(params.expect(user: [ :name, :email ]))
      redirect_to edit_account_path, status: :see_other, notice: "アカウント情報を更新しました。"
    else
      render :edit, status: :unprocessable_content
    end
  rescue ActiveRecord::RecordNotUnique
    @current_user.errors.add(:email, :taken)
    render :edit, status: :unprocessable_content
  end
end
