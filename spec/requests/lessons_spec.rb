require "rails_helper"

RSpec.describe "レッスン枠の登録", type: :request do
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

  let(:schedule) { school.weekly_schedules.create!(week_start_date: Date.new(2026, 12, 28)) }
  let(:room) { school.rooms.create!(name: "A室") }
  let(:teacher) { make_user(school, :teacher) }
  let(:fields) do
    { day: "2026-12-28", start_time: "08:00", end_time: "09:00",
      teacher_id: teacher.id, room_id: room.id, capacity: 3 }
  end

  def make_user(owner, role)
    owner.users.create!(role: role, name: "#{owner.name}#{role}", email: "#{role}@example.com",
      password: "example123", password_confirmation: "example123")
  end

  def submit(overrides = {})
    post weekly_schedule_lessons_path(schedule), params: { lesson: fields.merge(overrides) }
  end

  it "同じ教室の別の先生を選んで登録し、日本時間の日付と時刻で表示する" do
    login_as(:teacher)
    other.rooms.create!(name: "西専用")
    make_user(other, :teacher)
    make_user(school, :member)
    fields
    get new_weekly_schedule_lesson_path(schedule, day: fields[:day])
    expect(response.body).to include("東教室teacher", "A室")
    expect(response.body).not_to include("西専用", "西教室teacher", "東教室member")
    submit
    expect(response).to redirect_to(weekly_schedule_path(schedule))
    expect(schedule.lessons.sole.starts_at).to eq(Time.utc(2026, 12, 27, 23))
    follow_redirect!
    expect(response.body).to include("08:00〜09:00", "東教室teacher", "A室", "定員3人")
  end

  it "所属や役割が異なる講師と他教室の会場を拒否する" do
    login_as(:teacher)
    [ { teacher_id: make_user(other, :teacher).id }, { teacher_id: make_user(school, :member).id },
      { room_id: other.rooms.create!(name: "B室").id }, { teacher_id: "" }, { room_id: "" } ].each do |input|
      submit(input)
      expect(response).to have_http_status(:unprocessable_content)
    end
    expect(Lesson.count).to eq(0)
  end

  it "週外、終了が開始以前、時刻不正、定員不正の枠は保存しない" do
    login_as(:teacher)
    [ { day: "2027-01-04" }, { end_time: "08:00" }, { end_time: "07:59" }, { start_time: "25:00" },
      { capacity: 0 }, { capacity: -1 }, { capacity: "1.5" } ].each do |input|
      submit(input)
      expect(response).to have_http_status(:unprocessable_content)
    end
    expect(Lesson.count).to eq(0)
  end

  it "他教室や公開済みの時間割には追加できない" do
    login_as(:teacher)
    foreign = other.weekly_schedules.create!(week_start_date: schedule.week_start_date)
    post weekly_schedule_lessons_path(foreign), params: { lesson: fields }
    expect(response).to have_http_status(:not_found)
    schedule.update!(published_at: Time.current)
    submit
    expect(response).to have_http_status(:not_found)
    expect(Lesson.count).to eq(0)
  end

  it "未ログイン時と予約者の登録を拒否する" do
    submit
    expect(response).to redirect_to(new_session_path)
    login_as(:member)
    submit
    expect(response).to have_http_status(:forbidden)
    expect(Lesson.count).to eq(0)
  end
end
