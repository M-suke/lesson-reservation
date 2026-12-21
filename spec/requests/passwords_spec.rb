require "rails_helper"

RSpec.describe "パスワード変更", type: :request do
  let(:school) { School.create!(name: "東教室", weekly_limit: 2, reservation_day: 3, reservation_time: "20:00") }
  let(:user) do
    school.users.create!(name: "予約者", email: "member@example.com", role: :member,
                         password: "original123", password_confirmation: "original123")
  end
  let(:fields) { { current_password: "original123", password: "changed123", password_confirmation: "changed123" } }

  def login(password)
    post session_path, params: { session: { school_id: school.id, email: user.email, password: password } }
  end

  it "未ログインでは変更できない" do
    patch password_path, params: { password: fields }
    expect(response).to redirect_to(new_session_path)
  end

  it "変更後は再ログインが必要になり、新しいパスワードだけが使える" do
    login("original123")
    patch password_path, params: { password: fields.merge(role: "teacher", name: "別人") }
    expect(response).to redirect_to(new_session_path)
    expect(user.reload).to have_attributes(role: "member", name: "予約者")
    get edit_account_path
    expect(response).to redirect_to(new_session_path)
    login("original123")
    expect(response).to have_http_status(:unprocessable_content)
    login("changed123")
    expect(response).to redirect_to(root_path)
  end

  [
    { current_password: "incorrect" },
    { password_confirmation: "different" },
    { password_confirmation: nil },
    { password: "short", password_confirmation: "short" },
    { password: "あ" * 25, password_confirmation: "あ" * 25 },
    { password: "original123", password_confirmation: "original123" }
  ].each_with_index do |invalid, index|
    it "不正な入力では元のパスワードを維持する（ケース#{index + 1}）" do
      login("original123")
      expect {
        patch password_path, params: { password: fields.merge(invalid) }
      }.not_to change { user.reload.password_digest }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).not_to include("changed123", "original123")
    end
  end
end
