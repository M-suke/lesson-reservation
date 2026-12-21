class RoomsController < ApplicationController
  before_action :require_login, :require_teacher

  def new
    @rooms = current_school.rooms.order(:id)
    @room = current_school.rooms.build
  end

  def create
    @room = current_school.rooms.build(params.expect(room: [ :name ]))
    if @room.save
      redirect_to new_room_path, status: :see_other, notice: "会場を登録しました。"
    else
      render_form_error
    end
  rescue ActiveRecord::RecordNotUnique
    @room.errors.add(:name, :taken)
    render_form_error
  end

  private

  def render_form_error
    @rooms = current_school.rooms.order(:id)
    render :new, status: :unprocessable_content
  end
end
