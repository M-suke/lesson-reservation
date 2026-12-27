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

  describe "残席と週の残り回数" do
    let(:self_student) { member.students.create!(name: "本人") }
    let(:child) { member.students.create!(name: "子ども") }
    let(:preview) { timetable_preview_path(week, lesson) }

    before do
      week.publish!
      travel_to week.reservation_starts_at
      login(member)
    end

    def select_and_view(student)
      patch student_selection_path, params: { student_id: student.id }
      get timetable_path(week)
    end

    it "受講者ごとに回数を集計し、予約済みと満席を区別する" do
      Reservation.create!(student: self_student, lesson: lesson)
      select_and_view(self_student)
      expect(response.body).to include("本人さんのこの週の残り回数：1回", "残席：1人", "予約済み")
      expect(response.body).not_to include(preview)
      post preview
      expect(response).to redirect_to(timetable_path(week))
      select_and_view(child)
      expect(response.body).to include("子どもさんのこの週の残り回数：2回", "残席：1人", preview)
      Reservation.create!(student: member.students.create!(name: "兄"), lesson: lesson)
      get timetable_path(week)
      expect(response.body).to include("満席")
      expect(response.body).not_to include(preview)
      post preview
      expect(response).to redirect_to(timetable_path(week))
    end

    it "他週を除き、開始済みの枠も週上限に含める" do
      prior = school.weekly_schedules.create!(week_start_date: monday - 7, published_at: Time.current)
      earlier = prior.lessons.create!(teacher: teacher, room: lesson.room, capacity: 2,
        starts_at: lesson.starts_at - 7.days, ends_at: lesson.ends_at - 7.days)
      Reservation.create!(student: child, lesson: earlier)
      select_and_view(child)
      expect(response.body).to include("残り回数：2回")
      school.update!(weekly_limit: 1)
      later = week.lessons.create!(teacher: teacher, room: lesson.room, capacity: 2,
        starts_at: lesson.starts_at + 1.day, ends_at: lesson.ends_at + 1.day)
      Reservation.create!(student: child, lesson: lesson)
      travel_to lesson.ends_at
      get timetable_path(week)
      expect(response.body).to include("残り回数：0回", "残席：2人")
      expect(response.body).not_to include("予約内容を確認する")
      post timetable_preview_path(week, later)
      expect(response).to redirect_to(timetable_path(week))
    end

    it "未選択時は残席だけを表示する" do
      get timetable_path(week)
      expect(response.body).to include("残席：2人", "受講者を選択する")
      expect(response.body).not_to include("残り回数", preview)
    end
  end

  describe "予約の確定" do
    let(:student) { member.students.create!(name: "本人") }
    let(:later) do
      week.lessons.create!(teacher: teacher, room: lesson.room, capacity: 2,
        starts_at: lesson.starts_at + 1.day, ends_at: lesson.ends_at + 1.day)
    end

    def book(target = lesson, who = student)
      post timetable_reservations_path(week), params: { lesson_id: target.id, student_id: who.id }
    end

    before do
      later
      week.publish!
      travel_to week.reservation_starts_at
      login(member)
      patch student_selection_path, params: { student_id: student.id }
    end

    it "公開後に教室の受付を翌日に変更しても案内済みの時刻ちょうどに予約できる" do
      opening = Time.utc(2026, 12, 23, 11)
      travel_to opening - 1.hour
      school.update!(reservation_day: 4, reservation_time: "21:00")
      expect(week.reload.reservation_starts_at).to eq(opening)

      travel_to opening - 1.second
      get timetable_path(week)
      expect(response.body).to include("2026/12/23 20:00", "受付開始前")
      expect { book }.not_to change(Reservation, :count)

      travel_to opening
      get timetable_path(week)
      expect(response.body).to include("予約内容を確認する")
      expect { book }.to change { student.reservations.count }.by(1)
    end

    it "確認画面を開いた後に満席になれば確定せず、別の枠は予約できる" do
      post timetable_preview_path(week, lesson)
      expect(response.body).to include("予約を確定する")
      2.times do |i|
        Reservation.create!(lesson: lesson, student: member.students.create!(name: "家族#{i}"))
      end
      expect { book }.not_to change(Reservation, :count)
      expect(flash[:alert]).to include("満席")
      expect(student.reservations).to be_empty
      expect { book(later) }.to change { student.reservations.count }.by(1)
    end

    it "満席の枠を取り消すと本人の残り回数と席だけが戻り、同じ枠を再予約できる" do
      child = member.students.create!(name: "子")
      Reservation.create!(student: child, lesson: lesson)
      book
      book(later)
      get timetable_path(week)
      expect(response.body).to include("満席", "本人さんのこの週の残り回数：0回")

      target = student.reservations.find_by!(lesson: lesson)
      expect { delete reservation_path(target) }.to change { lesson.reservations.count }.from(2).to(1)
      get timetable_path(week)
      expect(response.body).to include("本人さんのこの週の残り回数：1回", timetable_preview_path(week, lesson))
      patch student_selection_path, params: { student_id: child.id }
      get timetable_path(week)
      expect(response.body).to include("子さんのこの週の残り回数：1回", "予約済み")

      patch student_selection_path, params: { student_id: student.id }
      expect { book }.to change { lesson.reservations.count }.from(1).to(2)
      expect(lesson.reservations.pluck(:student_id)).to contain_exactly(child.id, student.id)
      get timetable_path(week)
      expect(response.body).to include("満席", "本人さんのこの週の残り回数：0回")
    end

    it "開始後も予約を残し、週の残り回数を戻さない" do
      book
      travel_to lesson.starts_at + 1.second
      target = student.reservations.sole
      expect { delete reservation_path(target) }.not_to change { target.reload.attributes }
      get timetable_path(week)
      expect(response.body).to include("本人さんのこの週の残り回数：1回", "予約済み")
    end

    it "確認後に予約でき、初回の受講前に別日も予約できる" do
      post timetable_preview_path(week, lesson)
      expect(response.body).to include("予約を確定する")
      expect { book }.to change(Reservation, :count).by(1)
      follow_redirect!
      expect(response.body).to include("残席：1人", "残り回数：1回", "予約済み")
      expect { book(later) }.to change { student.reservations.count }.by(1)
    end

    it "別の予約者の受講者や選択変更前の受講者で確定できない" do
      other = school.users.create!(name: "別", role: :member, email: "another@example.com",
        password: "example123", password_confirmation: "example123")
      stranger = other.students.create!(name: "別人")
      expect { book(lesson, stranger) }.not_to change(Reservation, :count)
      patch student_selection_path, params: { student_id: member.students.create!(name: "子").id }
      expect { book }.not_to change(Reservation, :count)
    end

    it "別教室の時間割を指定できない" do
      other = school.dup
      other.save!
      foreign = other.weekly_schedules.create!(week_start_date: monday, published_at: Time.current)
      post timetable_reservations_path(foreign), params: { lesson_id: lesson.id, student_id: student.id }
      expect(response).to have_http_status(:not_found)
    end

    it "先生は確定できない" do
      delete session_path
      login(teacher)
      book
      expect(response).to have_http_status(:forbidden)
    end

    it "受付前と開始時刻以降は確定できない" do
      travel_to week.reservation_starts_at - 1.second
      expect { book }.not_to change(Reservation, :count)
      travel_to lesson.starts_at
      expect { book }.not_to change(Reservation, :count)
    end

    it "二重送信とDBへの重複登録を防ぐ" do
      book
      expect { book }.not_to change(Reservation, :count)
      expect(flash[:alert]).to include("予約済み")
      expect { Reservation.create!(student: student, lesson: lesson) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "同じ週の上限を受講者ごとに判定する" do
      school.update!(weekly_limit: 1)
      book
      expect { book(later) }.not_to change(Reservation, :count)
      expect(flash[:alert]).to include("上限")
      child = member.students.create!(name: "子")
      patch student_selection_path, params: { student_id: child.id }
      expect { book(later, child) }.to change { child.reservations.count }.by(1)
    end
  end
end
