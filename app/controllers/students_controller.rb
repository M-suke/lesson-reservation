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

  private

  def require_member
    head :forbidden unless @current_user.member?
  end
end
