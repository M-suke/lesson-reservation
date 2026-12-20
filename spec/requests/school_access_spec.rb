require "rails_helper"

RSpec.describe "教室設定の閲覧権限", type: :request do
  let(:settings) { { weekly_limit: 3, reservation_day: 3, reservation_time: "20:00" } }
  let(:school) { School.create!(**settings, name: "東教室") }
  let(:other) { School.create!(**settings, name: "西教室") }

  def login_as(role)
    password = "example123"
    user = school.users.create!(role: role, name: "テスト", email: "test@example.com",
                                password: password, password_confirmation: password)
    post session_path, params: { session: { school_id: school.id, email: user.email, password: password } }
    expect(response).to redirect_to(root_path)
  end

  it "先生は自分の教室の設定を確認でき、送信値で別の教室に切り替えられない" do
    login_as(:teacher)
    follow_redirect!
    expect(response.body).to include("教室設定を確認する")
    get school_path(school), params: { school_id: other.id }
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("東教室", "3回", "水曜日 20:00")
    expect(response.body).not_to include("西教室")
  end

  it "先生が他教室のURLを開いても設定を返さない" do
    login_as(:teacher)
    get school_path(other)
    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include("西教室")
  end

  it "予約者にはリンクを表示せず権限を指定しても拒否する" do
    login_as(:member)
    follow_redirect!
    expect(response.body).not_to include("教室設定を確認する")
    get school_path(school), params: { role: "teacher" }
    expect(response).to have_http_status(:forbidden)
  end

  it "ログイン前とログアウト後はログイン画面へ戻す" do
    get school_path(school)
    expect(response).to redirect_to(new_session_path)
    login_as(:teacher)
    delete session_path
    get school_path(school)
    expect(response).to redirect_to(new_session_path)
  end
end
