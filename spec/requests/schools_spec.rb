require "rails_helper"

RSpec.describe "スクール開設", type: :request do
  let(:school) { { name: "音楽教室", weekly_limit: 3, reservation_day: 3, reservation_time: "20:00" } }
  let(:teacher) do
    { name: "先生", email: "Teacher@example.com", password: "sample1234", password_confirmation: "sample1234" }
  end

  it "開設画面で教室と先生の情報を入力できる" do
    get new_school_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("teacher[email]", "school[weekly_limit]")
  end

  it "新しい教室の先生として登録し、指定された権限や教室IDを無視する" do
    post schools_path, params: { school: school, teacher: teacher.merge(role: "member", school_id: -1) }
    expect(response).to redirect_to(root_path)
    user = School.last.users.sole
    expect(user).to be_teacher
    expect(user.email).to eq("teacher@example.com")
    expect(user.authenticate(teacher[:password])).to eq(user)
    expect(user.school.weekly_limit).to eq(3)
  end

  it "確認用パスワードが違う場合はどちらも保存しない" do
    expect {
      post schools_path, params: { school: school, teacher: teacher.merge(password_confirmation: "different") }
    }.not_to change { [ School.count, User.count ] }
    expect(response).to have_http_status(422)
    expect(response.body).to include("同じパスワード")
    expect(response.body).not_to include("sample1234")
  end

  it "週の上限が0の場合はどちらも保存しない" do
    expect {
      post schools_path, params: { school: school.merge(weekly_limit: 0), teacher: teacher }
    }.not_to change { [ School.count, User.count ] }
    expect(response).to have_http_status(422)
  end

  it "同じメールアドレスは別の教室でのみ再利用できる" do
    2.times { post schools_path, params: { school: school, teacher: teacher } }
    expect(User.distinct.count(:school_id)).to eq(2)
    expect(School.last.users.build(teacher.merge(role: :member))).not_to be_valid
  end
end
