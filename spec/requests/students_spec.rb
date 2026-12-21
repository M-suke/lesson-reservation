require "rails_helper"

RSpec.describe "受講者登録", type: :request do
  let(:school) { School.create!(name: "東教室", weekly_limit: 2, reservation_day: 3, reservation_time: "20:00") }
  let(:credentials) { { password: "example123", password_confirmation: "example123" } }
  let(:member) { school.users.create!(**credentials, role: :member, name: "本人", email: "member@example.com") }

  def login(user)
    post session_path, params: { session: { school_id: school.id, email: user.email, password: credentials[:password] } }
    expect(response).to redirect_to(root_path)
  end

  it "本人だけを登録できる" do
    login(member)
    get new_student_path
    expect(response.body).to include("まだ受講者がいません")
    post students_path, params: { student: { name: member.name } }
    expect(response).to redirect_to(new_student_path)
    expect(member.students.pluck(:name)).to eq([ member.name ])
  end

  it "本人を登録せずにきょうだいを追加し、後から本人も登録できる" do
    login(member)
    %w[花子 太郎].each do |name|
      post students_path, params: { student: { name: name } }
    end
    expect(member.students.pluck(:name)).to match_array(%w[花子 太郎])
    post students_path, params: { student: { name: member.name } }
    follow_redirect!
    expect(response.body).to include("花子", "太郎", member.name)
    expect(member.students.count).to eq(3)
  end

  it "他の予約者の受講者を表示せず、送信値で登録先を変えられない" do
    other = school.users.create!(**credentials, role: :member, name: "別の予約者", email: "other@example.com")
    other.students.create!(name: "別の家庭の受講者")
    login(member)
    post students_path, params: { student: { name: " 花子 ", user_id: other.id } }
    follow_redirect!
    expect(response.body).not_to include("別の家庭の受講者")
    expect(member.students.pluck(:name)).to eq([ "花子" ])
  end

  it "空白のみ、または256文字以上の氏名は保存しない" do
    login(member)
    [ "   ", "あ" * 256 ].each do |name|
      expect {
        post students_path, params: { student: { name: name } }
      }.not_to change(Student, :count)
      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  it "先生は登録画面を開くことも直接登録することもできない" do
    login(school.users.create!(**credentials, role: :teacher, name: "先生", email: "teacher@example.com"))
    get new_student_path
    expect(response).to have_http_status(:forbidden)
    expect {
      post students_path, params: { student: { name: "花子" } }
    }.not_to change(Student, :count)
    expect(response).to have_http_status(:forbidden)
  end

  it "未ログインならログイン画面へ戻す" do
    get new_student_path
    expect(response).to redirect_to(new_session_path)
    expect {
      post students_path, params: { student: { name: "花子" } }
    }.not_to change(Student, :count)
    expect(response).to redirect_to(new_session_path)
  end
end
