class HomeController < ApplicationController
  def index
    return unless @current_user&.member?

    @students = @current_user.students.order(:id).to_a
    @selected_student = @students.find { |student| student.id == session[:student_id] }
  end
end
