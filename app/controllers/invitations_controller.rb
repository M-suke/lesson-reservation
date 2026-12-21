class InvitationsController < ApplicationController
  before_action :require_login, :require_teacher, only: [ :new, :create ]

  def join
    no_store
    render plain: "招待URLからの登録は準備中です。"
  end

  def new
  end

  def create
    role = params.permit(invitation: [ :role ]).dig(:invitation, :role)
    unless Invitation.roles.key?(role)
      flash.now[:alert] = "招待する役割を選択してください。"
      return render :new, status: :unprocessable_content
    end

    @invitation, token = Invitation.issue!(school: current_school, role: role)
    @invitation_url = join_url(token: token)
    render :new, status: :created
  end
end
