require "rails_helper"

RSpec.describe "週間時間割の下書き", type: :request do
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

  let(:monday) { Date.new(2026, 12, 28) }

  def create_schedule(date)
    post weekly_schedules_path, params: { weekly_schedule: {
      week_start_date: date, school_id: other.id, published_at: Time.current, reservation_starts_at: Time.current
    } }
  end

  it "所属教室の下書きを作成し、年をまたいで月曜から日曜まで表示する" do
    login_as(:teacher)
    get new_weekly_schedule_path
    expect(response.body).to include("下書きを作成する")
    create_schedule(monday)
    schedule = school.weekly_schedules.sole
    expect(schedule.published_at).to be_nil
    expect(schedule.reservation_starts_at).to be_nil
    expect(response).to redirect_to(weekly_schedule_path(schedule))
    follow_redirect!
    expect(response.body).to include("週間時間割（下書き）", "2026/12/28（月）", "2027/01/03（日）")
    expect(response.body.scan(/<h2>/).size).to eq(7)
    get new_weekly_schedule_path
    expect(response.body).to include(weekly_schedule_path(schedule))
  end

  it "別教室と同じ週は登録でき、同じ教室の重複はDBでも拒否する" do
    login_as(:teacher)
    foreign = other.weekly_schedules.create!(week_start_date: monday)
    get weekly_schedule_path(foreign)
    expect(response).to have_http_status(:not_found)
    create_schedule(monday)
    create_schedule(monday)
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("作成済みです")
    schedule = school.weekly_schedules.sole
    expect { schedule.dup.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "月曜以外や未入力を拒否する" do
    login_as(:teacher)
    [ monday + 1, monday + 6, "" ].each do |date|
      create_schedule(date)
      expect(response).to have_http_status(:unprocessable_content)
    end
    expect(school.weekly_schedules).to be_empty
  end

  it "未ログイン時と予約者には下書きを公開せず作成も拒否する" do
    draft = school.weekly_schedules.create!(week_start_date: monday)
    get weekly_schedule_path(draft)
    expect(response).to redirect_to(new_session_path)
    create_schedule(monday + 7)
    expect(response).to redirect_to(new_session_path)
    login_as(:member)
    get root_path
    expect(response.body).not_to include(new_weekly_schedule_path)
    get new_weekly_schedule_path
    expect(response).to have_http_status(:forbidden)
    get weekly_schedule_path(draft)
    expect(response).to have_http_status(:forbidden)
    create_schedule(monday + 7)
    expect(response).to have_http_status(:forbidden)
    expect(school.weekly_schedules.count).to eq(1)
  end

  describe "時間割の公開" do
    include ActiveSupport::Testing::TimeHelpers

    let(:week) { school.weekly_schedules.create!(week_start_date: monday) }
    let(:path) { publish_weekly_schedule_path(week) }

    def prepare_week
      login_as(:teacher)
      week.lessons.create!(teacher: school.users.sole, room: school.rooms.create!(name: "A室"),
        starts_at: Time.utc(2026, 12, 28, 1), ends_at: Time.utc(2026, 12, 28, 2), capacity: 2)
    end

    it "前週の水曜20時を保存し、設定変更や再送後も確定日時を維持する" do
      travel_to Time.utc(2026, 12, 21)
      prepare_week
      get weekly_schedule_path(week)
      expect(response.body).to include("この週を公開する", "2026/12/23 20:00")
      patch path
      expect(response).to redirect_to(weekly_schedule_path(week))
      expect(week.reload.published_at).to eq(Time.current)
      expect(week.reservation_starts_at).to eq(Time.utc(2026, 12, 23, 11))
      school.update!(reservation_day: 0, reservation_time: "12:00")
      travel 1.day
      patch path
      follow_redirect!
      expect(response.body).to include("2026/12/23 20:00", "2026/12/21 09:00")
      expect(response.body).not_to include("この週を公開する", "レッスン枠を追加")
      get new_weekly_schedule_path
      expect(response.body).to include("公開済みの時間割", weekly_schedule_path(week))
    end

    it "日曜の深夜を対象週の直前の日曜日として扱う" do
      travel_to Time.utc(2026, 12, 20)
      prepare_week
      school.update!(reservation_day: 0, reservation_time: "00:15")
      patch path
      expect(week.reload.reservation_starts_at).to eq(Time.utc(2026, 12, 26, 15, 15))
    end

    it "予定後の公開では公開時刻から受け付ける" do
      travel_to Time.utc(2026, 12, 24)
      prepare_week
      patch path
      expect(week.reload.reservation_starts_at).to eq(Time.current)
      expect(week.published_at).to eq(Time.current)
    end

    it "空の週は公開しない" do
      login_as(:teacher)
      patch path
      follow_redirect!
      expect(response.body).to include("先にレッスン枠を登録してください")
      expect(week.reload.published_at).to be_nil
    end

    it "他教室の先生は公開できない" do
      login_as(:teacher)
      foreign = other.weekly_schedules.create!(week_start_date: monday)
      patch publish_weekly_schedule_path(foreign)
      expect(response).to have_http_status(:not_found)
    end

    it "未ログインと予約者の公開を拒否する" do
      patch path
      expect(response).to redirect_to(new_session_path)
      login_as(:member)
      patch path
      expect(response).to have_http_status(:forbidden)
      expect(week.reload.published_at).to be_nil
    end
  end
end
