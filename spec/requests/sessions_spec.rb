require "rails_helper"

RSpec.describe "教室別ログイン", type: :request do
  let(:settings) { { weekly_limit: 2, reservation_day: 3, reservation_time: "20:00" } }
  let(:first) { School.create!(**settings, name: "東教室") }
  let(:second) { School.create!(**settings, name: "西教室") }
  let(:email) { "test@example.com" }

  before do
    first.users.create!(name: "先生A", role: :teacher, email: email,
                        password: "teacher123", password_confirmation: "teacher123")
    second.users.create!(name: "生徒B", role: :member, email: email,
                         password: "student123", password_confirmation: "student123")
  end

  def login(id, password)
    post session_path, params: { session: { school_id: id, email: email.upcase, password: password } }
  end

  it "共通ヘッダーからログアウトするとログイン画面に戻り、再訪しても個人情報が表示されない" do
    login(first.id, "teacher123")
    follow_redirect!
    expect(response.body).to include("ログアウト", "先生A")
    expect(response.headers["Cache-Control"]).to include("no-store")

    delete session_path
    expect(response).to redirect_to(new_session_path)
    follow_redirect!
    expect(response.body).to include("ログアウトしました。")
    expect(session[:user_id]).to be_nil

    get root_path
    expect(response.body).not_to match(/先生A|東教室|先生用メニュー|ログアウト/)

    delete session_path
    expect(response).to redirect_to(new_session_path)
    expect(flash[:alert]).to eq("ログインしてください。")
  end

  it "教室を選べる" do
    get new_session_path
    expect(response.body).to include("東教室", "西教室", "session[school_id]")
  end

  it "同じメールアドレスでも選択した教室の権限で案内する" do
    login(first.id, "teacher123")
    expect(response).to redirect_to(root_path)
    follow_redirect!
    expect(response.body).to include("先生用メニュー", "東教室", "先生A")
    login(second.id, "student123")
    expect(response).to redirect_to(root_path)
    follow_redirect!
    expect(response.body).to include("予約者用メニュー", "西教室", "生徒B")
    expect(response.body).not_to include("先生A")
  end

  it "別の教室のパスワードではログインできない" do
    login(second.id, "teacher123")
    expect(response).to have_http_status(422)
    expect(response.body).not_to include("teacher123")
    get root_path
    expect(response.body).not_to include("メニュー")
  end

  it "教室未選択や不正なIDを拒否する" do
    [ "", "#{first.id}abc" ].each do |id|
      login(id, "teacher123")
      expect(response).to have_http_status(422)
    end
  end
end
