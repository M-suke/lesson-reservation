class StudentsController < ApplicationController
  before_action :require_login, :require_member

  def new
    @student = @current_user.students.build
  end

  def create
    @student = @current_user.students.build(params.expect(student: [ :name ]))
    if @student.save
      redirect_to new_student_path, status: :see_other, notice: "受講者を登録しました。"
    else
      render :new, status: :unprocessable_content
    end
  end

  def select_student
    id = params[:student_id].to_s
    student = @current_user.students.find_by(id: id) if id.match?(/\A[1-9]\d{0,18}\z/)
    return head :not_found unless student

    session[:student_id] = student.id
    redirect_to root_path, status: :see_other
  end

  private

  def require_member
    head :forbidden unless @current_user.member?
  end
end
