require "rails_helper"

RSpec.describe "予約一覧と参加者", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:school) { School.create!(name: "東教室", weekly_limit: 2, reservation_day: 3, reservation_time: "20:00") }
  let(:teacher) { account(:teacher, "先生") }
  let(:member) { account(:member, "予約者") }
  let(:student) { member.students.create!(name: "本人") }
  let(:room) { school.rooms.create!(name: "第一室") }
  let(:week) { school.weekly_schedules.create!(week_start_date: Date.new(2026, 12, 28)) }
  let(:lesson) { slot(0) }
  let(:reservation) { Reservation.create!(student: student, lesson: lesson) }

  def account(role, name, target = school)
    target.users.create!(name: name, role: role, email: "#{role}#{target.users.count}@example.com",
      password: "example123", password_confirmation: "example123")
  end

  def slot(offset)
    start = Time.utc(2026, 12, 27, 23) + offset.days
    week.lessons.create!(teacher: teacher, room: room, capacity: 2, starts_at: start, ends_at: start + 1.hour)
  end

  def login(user)
    post session_path, params: { session: { school_id: user.school_id, email: user.email, password: "example123" } }
  end

  before do
    travel_to Time.utc(2026, 12, 27, 16)
    lesson
    week.publish!
  end

  def check_list(path)
    Bullet.enable = true
    Bullet.start_request
    get path
    expect(response).to have_http_status(:ok)
    expect(Bullet.notification?).to be(false), -> { Bullet.warnings.inspect }
  ensure
    Bullet.end_request
    Bullet.enable = false
  end

  context "複数枠の一覧でN+1が発生しないこと" do
    before do
      reservation
      second = week.lessons.create!(teacher: account(:teacher, "山田先生"), room: school.rooms.create!(name: "第二室"),
        capacity: 2, starts_at: lesson.ends_at, ends_at: lesson.ends_at + 1.hour)
      Reservation.create!(student: member.students.create!(name: "子ども"), lesson: second)
    end

    it "週間レッスンに両方の講師・会場と残席を表示する" do
      login(member)
      patch student_selection_path, params: { student_id: student.id }
      check_list(timetable_path(week))
      expect(response.body).to include("先生 ／ 第一室", "山田先生 ／ 第二室")
      expect(response.body.scan("残席：1人").size).to eq(2)
    end

    it "予約一覧に親子それぞれの予約を表示する" do
      login(member)
      check_list(reservations_path)
      expect(response.body).to include("本人さん", "子どもさん", "第一室", "第二室", "山田先生")
    end

    it "当日の参加者一覧に各枠の受講者を表示する" do
      login(teacher)
      check_list(participants_path)
      expect(response.body).to include("本人", "子ども", "第一室", "第二室", "山田先生")
      expect(response.body.scan("参加者：1人").size).to eq(2)
    end
  end

  it "管理する全員を日本時間の日時順に表示し、他人の予約は操作できない" do
    Reservation.create!(student: member.students.create!(name: "子ども"), lesson: slot(1))
    reservation
    other = Reservation.create!(student: account(:member, "別人").students.create!(name: "他の受講者"), lesson: lesson)
    login(member)
    get reservations_path
    expect(response.body).to include("2026/12/28 08:00〜09:00", "担当：先生", "第一室", "キャンセルの確認")
    expect(response.body.index("本人さん")).to be < response.body.index("子どもさん")
    expect(response.body).not_to include("他の受講者")
    expect { delete reservation_path(other) }.not_to change(Reservation, :count)
    expect(response).to have_http_status(:not_found)
  end

  it "開始直前まで対象の1件だけ取り消し、残席と週の残り回数が戻る" do
    reservation
    Reservation.create!(student: student, lesson: slot(1))
    login(member)
    patch student_selection_path, params: { student_id: student.id }
    get timetable_path(week)
    expect(response.body).to include("残り回数：0回", "残席：1人")
    travel_to lesson.starts_at - 1.second
    expect { delete reservation_path(reservation) }.to change(Reservation, :count).by(-1)
    expect(response).to redirect_to(reservations_path)
    expect(lesson.reservations).to be_empty
    get timetable_path(week)
    expect(response.body).to include("残り回数：1回", "残席：2人")
  end

  it "開始時刻にはボタンを隠し直接の取り消しも拒否する" do
    reservation
    login(member)
    travel_to lesson.starts_at
    get reservations_path
    expect(response.body).not_to include("キャンセルを確定する")
    expect { delete reservation_path(reservation) }.not_to change(Reservation, :count)
  end

  it "日本時間の当日分だけを表示し予約と取消を反映する" do
    slot(1)
    login(teacher)
    get participants_path
    expect(response.body.scan("参加者：0人").size).to eq(1)
    reservation
    get participants_path
    expect(response.body).to include("本人", "参加者：1人", "第一室")
    reservation.cancel
    get participants_path
    expect(response.body).to include("参加者：0人")
    expect(response.body).not_to include("本人")
  end

  it "他教室の先生には参加者も予約も開示しない" do
    reservation
    other = school.dup
    other.save!
    login(account(:teacher, "別教室", other))
    get participants_path
    expect(response.body).to include("今日のレッスンはありません")
    get reservations_path
    expect(response).to have_http_status(:forbidden)
    delete reservation_path(reservation)
    expect(response).to have_http_status(:forbidden)
  end

  it "未ログイン時はログインへ誘導し、予約者には名簿を開示しない" do
    get reservations_path
    expect(response).to redirect_to(new_session_path)
    get participants_path
    expect(response).to redirect_to(new_session_path)
    login(member)
    get participants_path
    expect(response).to have_http_status(:forbidden)
    get reservations_path
    expect(response.body).to include("予約はありません")
  end

  describe "予約のアクセス制御" do
    before { reservation }

    it "未ログインでは一覧を閲覧できず、直接取り消しても予約は残る" do
      get reservations_path
      expect(response).to redirect_to(new_session_path)
      expect { delete reservation_path(reservation) }.not_to change { reservation.reload.attributes }
      expect(response).to redirect_to(new_session_path)
    end

    shared_examples "管理外の予約" do
      it "予約一覧に含めず、受講者の選択と予約の取り消しも拒否する" do
        login(viewer)
        get reservations_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("予約はありません")
        expect(response.body).not_to include(student.name, reservation_path(reservation))

        patch student_selection_path, params: { student_id: student.id }
        expect(response).to have_http_status(:not_found)
        expect { delete reservation_path(reservation) }.not_to change { reservation.reload.attributes }
        expect(response).to have_http_status(:not_found)
      end
    end

    context "同じ教室の別の予約者" do
      let(:viewer) { account(:member, "別の予約者") }

      include_examples "管理外の予約"
    end

    context "同じメールアドレスで別教室にログインした予約者" do
      let(:viewer) do
        other = school.dup
        other.save!
        other.users.create!(role: :member, name: "別教室", email: member.email,
          password: "example123", password_confirmation: "example123")
      end

      include_examples "管理外の予約"

      it "別教室の公開済み時間割を開けず、自分の受講者でもその枠には予約できない" do
        child = viewer.students.create!(name: "別教室の子")
        login(viewer)
        patch student_selection_path, params: { student_id: child.id }
        expect(response).to redirect_to(root_path)
        get timetable_path(week)
        expect(response).to have_http_status(:not_found)
        expect {
          post timetable_reservations_path(week), params: { lesson_id: lesson.id, student_id: child.id }
        }.not_to change(Reservation, :count)
        expect(response).to have_http_status(:not_found)
      end
    end
  end
end
