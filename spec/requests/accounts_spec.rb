require "rails_helper"

RSpec.describe "アカウント設定", type: :request do
  let(:settings) { { weekly_limit: 3, reservation_day: 3, reservation_time: "20:00" } }
  let(:school) { School.create!(**settings, name: "東教室") }
  let(:other) { School.create!(**settings, name: "西教室") }
  let(:credentials) { { password: "example123", password_confirmation: "example123" } }
  let(:user) { school.users.create!(**credentials, role: :member, name: "旧名", email: "old@example.com") }

  def login(email)
    post session_path, params: { session: { school_id: school.id, email: email, password: credentials[:password] } }
    expect(response).to redirect_to(root_path)
  end

  it "未ログインでは閲覧も更新もできない" do
    get edit_account_path
    expect(response).to redirect_to(new_session_path)
    patch account_path, params: { user: { name: "変更" } }
    expect(response).to redirect_to(new_session_path)
  end

  it "別教室と同じメールに変更でき、所属や権限は変わらず新しいメールでログインできる" do
    teacher = other.users.create!(**credentials, role: :teacher, name: "先生", email: "new@example.com")
    login(user.email)
    follow_redirect!
    expect(response.body).to include(edit_account_path)
    get edit_account_path
    expect(response.body).to include(user.email, user.name)
    patch account_path, params: { user: { id: teacher.id, school_id: other.id, role: "teacher",
                                         name: "新名", email: "NEW@example.com" } }
    expect(response).to redirect_to(edit_account_path)
    expect(user.reload).to have_attributes(name: "新名", email: "new@example.com", role: "member", school: school)
    expect(teacher.reload.name).to eq("先生")
    delete session_path
    login("new@example.com")
  end

  it "先生も氏名を変更でき、教室内でメールが重複したときは変更を保存しない" do
    teacher = school.users.create!(**credentials, role: :teacher, name: "先生", email: "staff@example.com")
    login(teacher.email)
    patch account_path, params: { user: { name: "新しい氏名" } }
    expect(teacher.reload.name).to eq("新しい氏名")
    patch account_path, params: { user: { name: "未保存", email: user.email.upcase } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("すでに使われている")
    expect(teacher.reload).to have_attributes(name: "新しい氏名", email: "staff@example.com")
  end
end
