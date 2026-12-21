require "rails_helper"

RSpec.describe "教室設定の閲覧と変更", type: :request do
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

  describe "教室設定の変更" do
    let(:changes) { { name: "新教室", weekly_limit: 1, reservation_day: 0, reservation_time: "09:30" } }

    it "所属する先生が設定を変更し、日本時間で確認できる" do
      login_as(:teacher)
      get edit_school_path(school)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("東教室", "20:00", "変更を保存する")
      patch school_path(school), params: { school: changes.merge(id: other.id) }
      expect(response).to redirect_to(school_path(school))
      follow_redirect!
      expect(response.body).to include("新教室", "1回", "日曜日 09:30")
      expect(other.reload.name).to eq("西教室")
    end

    it "週上限が0以下なら他の項目も保存しない" do
      login_as(:teacher)
      [ 0, -1 ].each do |limit|
        patch school_path(school), params: { school: changes.merge(weekly_limit: limit) }
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("1以上の整数")
        expect(school.reload.weekly_limit).to eq(3)
        expect(school.name).to eq("東教室")
      end
    end

    it "先生でも他教室の編集と更新はできない" do
      login_as(:teacher)
      get edit_school_path(other)
      expect(response).to have_http_status(:not_found)
      patch school_path(other), params: { school: changes }
      expect(response).to have_http_status(:not_found)
      expect(other.reload.name).to eq("西教室")
    end

    it "未ログイン時と予約者の編集と更新を拒否する" do
      get edit_school_path(school)
      expect(response).to redirect_to(new_session_path)
      patch school_path(school), params: { school: changes }
      expect(response).to redirect_to(new_session_path)
      login_as(:member)
      get edit_school_path(school)
      expect(response).to have_http_status(:forbidden)
      patch school_path(school), params: { school: changes }
      expect(response).to have_http_status(:forbidden)
      expect(school.reload.name).to eq("東教室")
    end
  end
end
