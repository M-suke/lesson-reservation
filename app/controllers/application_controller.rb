class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes
  before_action :load_current_user

  private

  def load_current_user
    return unless session[:user_id]

    @current_user = User.find_by(id: session[:user_id])
    no_store
  end

  def current_school
    @current_user.school
  end

  def require_teacher
    head :forbidden unless @current_user.teacher?
  end

  def require_login
    redirect_to new_session_path, alert: "ログインしてください。" unless @current_user
  end
end
