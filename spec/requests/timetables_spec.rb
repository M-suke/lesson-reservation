require "rails_helper"

RSpec.describe "予約者の時間割", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:school) { School.create!(name: "東教室", weekly_limit: 2, reservation_day: 3, reservation_time: "20:00") }
  let(:member) { user(:member, "予約者") }
  let(:teacher) { user(:teacher, "山田先生") }
  let(:monday) { Date.new(2026, 12, 28) }
  let(:week) { school.weekly_schedules.create!(week_start_date: monday) }
  let(:lesson) do
    week.lessons.create!(teacher: teacher, room: school.rooms.create!(name: "A室"), capacity: 2,
      starts_at: Time.utc(2026, 12, 27, 23), ends_at: Time.utc(2026, 12, 28))
  end

  def user(role, name)
    school.users.create!(name: name, role: role, email: "#{role}@example.com",
      password: "example123", password_confirmation: "example123")
  end

  def login(account)
    post session_path, params: { session: { school_id: school.id, email: account.email, password: "example123" } }
  end

  before do
    travel_to Time.utc(2026, 12, 21)
    lesson
  end

  it "受付前でも公開週の月曜から日曜までを日本時間で表示する" do
    login(member)
    get root_path
    expect(response.body).to include(timetables_path)
    get timetables_path
    expect(response.body).to include("公開された時間割はありません")
    week.publish!
    get timetables_path
    expect(response.body).to include(timetable_path(week))
    get timetable_path(week)
    expect(response.body).to include("2026/12/28（月）", "2027/01/03（日）", "08:00〜09:00", "山田先生", "A室", "2026/12/23 20:00")
    expect(response.body.scan("<h2>").size).to eq(7)
  end

  it "下書きと別教室の公開週を一覧と直接アクセスから除く" do
    login(member)
    other = school.dup
    other.save!
    foreign = other.weekly_schedules.create!(week_start_date: monday, published_at: Time.current)
    get timetables_path
    expect(response.body).to include("公開された時間割はありません")
    [ week, foreign ].each do |target|
      get timetable_path(target)
      expect(response).to have_http_status(:not_found)
    end
  end

  it "未ログインと先生は予約者用の画面を利用できない" do
    get timetables_path
    expect(response).to redirect_to(new_session_path)
    login(teacher)
    get timetables_path
    expect(response).to have_http_status(:forbidden)
  end

  describe "受付期間" do
    let(:path) { timetable_preview_path(week, lesson) }

    before do
      login(member)
      patch student_selection_path, params: { student_id: member.students.create!(name: "本人").id }
    end

    it "受付開始からレッスン直前までだけ確認できる" do
      week.publish!
      travel_to week.reservation_starts_at - 1.second
      get timetable_path(week)
      expect(response.body).to include("受付開始前")
      post path
      expect(response).to have_http_status(:forbidden)
      travel 1.second
      get timetable_path(week)
      expect(response.body).to include(path)
      post path
      expect(response.body).to include("受講者：本人")
      travel_to lesson.starts_at - 1.second
      post path
      expect(response).to have_http_status(:ok)
      travel 1.second
      post path
      expect(response).to have_http_status(:forbidden)
      get timetable_path(week)
      expect(response.body).to include("受付終了")
    end

    it "下書きへの直接送信を拒否し、公開が遅れれば公開時から受け付ける" do
      travel_to Time.utc(2026, 12, 24)
      post path
      expect(response).to have_http_status(:not_found)
      week.publish!
      post path
      expect(response).to have_http_status(:ok)
    end
  end
end
