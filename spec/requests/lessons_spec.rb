require "rails_helper"

RSpec.describe "レッスン枠の登録・編集・削除", type: :request do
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

  it "下書きの最後の枠を削除すると公開できず、再登録すれば公開できる" do
    login_as(:teacher)
    submit
    slot = schedule.lessons.sole
    delete weekly_schedule_lesson_path(schedule, slot), params: { version: slot.updated_at.iso8601(6) }
    expect(schedule.lessons.reload).to be_empty

    patch publish_weekly_schedule_path(schedule)
    expect(flash[:alert]).to include("先にレッスン枠を登録")
    expect(schedule.reload).to have_attributes(published_at: nil, reservation_starts_at: nil)

    submit(capacity: 4)
    patch publish_weekly_schedule_path(schedule)
    expect(schedule.reload.published_at).to be_present
    expect(schedule.reservation_starts_at).to be_present
    expect(schedule.lessons.sole.capacity).to eq(4)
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

  describe "下書きの編集と削除" do
    let!(:lesson) do
      schedule.lessons.create!(teacher: teacher, room: room, capacity: 3,
        starts_at: Time.utc(2026, 12, 27, 23), ends_at: Time.utc(2026, 12, 28))
    end
    let(:path) { weekly_schedule_lesson_path(schedule, lesson) }
    let(:edit_path) { edit_weekly_schedule_lesson_path(schedule, lesson) }

    it "同じ講師または同じ会場が重なる場合に理由を表示する" do
      login_as(:teacher)
      second_room = school.rooms.create!(name: "B室")
      second_teacher = school.users.find_by!(email: "test@example.com")
      submit(room_id: second_room.id, start_time: "07:30", end_time: "08:01")
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("担当講師が別のレッスン")
      expect(response.body).not_to include("会場が別のレッスン")
      submit(teacher_id: second_teacher.id, start_time: "08:59", end_time: "09:30")
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("会場が別のレッスン")
      expect(response.body).not_to include("担当講師が別のレッスン")
      expect(schedule.lessons.reload.sole).to eq(lesson)
    end

    it "完全一致、既存枠を含む場合、既存枠に含まれる場合を拒否する" do
      login_as(:teacher)
      [ [ "08:00", "09:00" ], [ "07:30", "09:30" ], [ "08:10", "08:50" ] ].each do |from, to|
        submit(start_time: from, end_time: to)
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("担当講師が別のレッスン", "会場が別のレッスン")
      end
      expect(schedule.lessons.reload.sole).to eq(lesson)
    end

    it "講師と会場が両方異なれば同じ時間に開講できる" do
      login_as(:teacher)
      submit(teacher_id: school.users.find_by!(email: "test@example.com").id,
        room_id: school.rooms.create!(name: "B室").id)
      expect(response).to redirect_to(weekly_schedule_path(schedule))
      expect(schedule.lessons.count).to eq(2)
    end

    it "直前と直後の連続枠は登録できる" do
      login_as(:teacher)
      submit(start_time: "07:00", end_time: "08:00")
      submit(start_time: "09:00", end_time: "10:00")
      expect(schedule.lessons.count).to eq(3)
    end

    it "編集対象自身は除外し、別の枠と重なる変更では元の時刻を保つ" do
      login_as(:teacher)
      patch path, params: { lesson: fields.merge(capacity: 6) }
      expect(lesson.reload.capacity).to eq(6)
      submit(start_time: "09:00", end_time: "10:00")
      patch path, params: { lesson: fields.merge(end_time: "09:01") }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("担当講師が別のレッスン", "会場が別のレッスン")
      expect(lesson.reload.ends_at).to eq(Time.utc(2026, 12, 28))
    end

    it "現在の日時を日本時間で表示し、同じ枠の全項目を変更する" do
      login_as(:teacher)
      get weekly_schedule_path(schedule)
      expect(response.body).to include(edit_path)
      get edit_path
      expect(response.body).to include('value="08:00"', 'value="09:00"', "変更を保存する")
      new_teacher = school.users.find_by!(email: "test@example.com")
      new_room = school.rooms.create!(name: "B室")
      patch path, params: { lesson: { day: "2027-01-03", start_time: "13:30", end_time: "14:30",
        teacher_id: new_teacher.id, room_id: new_room.id, capacity: 5 } }
      expect(response).to redirect_to(weekly_schedule_path(schedule))
      expect(schedule.lessons.reload.sole).to eq(lesson)
      expect(lesson.reload).to have_attributes(teacher: new_teacher, room: new_room, capacity: 5,
        starts_at: Time.utc(2027, 1, 3, 4, 30), ends_at: Time.utc(2027, 1, 3, 5, 30))
    end

    it "不正な入力では編集画面を再表示し、元の枠を維持する" do
      login_as(:teacher)
      original = lesson.attributes
      [ { day: "2027-01-04" }, { end_time: "07:00" }, { capacity: 0 },
        { teacher_id: make_user(other, :teacher).id }, { teacher_id: make_user(school, :member).id },
        { room_id: other.rooms.create!(name: "他室").id } ].each do |input|
        patch path, params: { lesson: fields.merge(input) }
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("変更を保存する")
        expect(lesson.reload.attributes).to eq(original)
      end
    end

    it "他教室の枠は自教室の時間割に紐づけ直しても編集できない" do
      login_as(:teacher)
      foreign = other.weekly_schedules.create!(week_start_date: schedule.week_start_date)
      target = foreign.lessons.create!(teacher: make_user(other, :teacher), room: other.rooms.create!(name: "西室"),
        starts_at: lesson.starts_at, ends_at: lesson.ends_at, capacity: 1)
      [ foreign, schedule ].each do |week|
        get edit_weekly_schedule_lesson_path(week, target)
        expect(response).to have_http_status(:not_found)
        patch weekly_schedule_lesson_path(week, target), params: { lesson: fields }
        expect(response).to have_http_status(:not_found)
      end
      expect(target.reload.capacity).to eq(1)
    end

    it "公開後は編集リンクを隠し、開いていたフォームからも更新できない" do
      login_as(:teacher)
      get edit_path
      expect(response).to have_http_status(:ok)
      schedule.update!(published_at: Time.current)
      get weekly_schedule_path(schedule)
      expect(response.body).not_to include(edit_path)
      get edit_path
      expect(response).to have_http_status(:not_found)
      patch path, params: { lesson: fields.merge(capacity: 4) }
      expect(response).to have_http_status(:not_found)
      expect(lesson.reload.capacity).to eq(3)
    end

    it "未ログイン時と予約者の更新を拒否する" do
      patch path, params: { lesson: fields.merge(capacity: 4) }
      expect(response).to redirect_to(new_session_path)
      login_as(:member)
      patch path, params: { lesson: fields.merge(capacity: 4) }
      expect(response).to have_http_status(:forbidden)
      expect(lesson.reload.capacity).to eq(3)
    end

    it "日時を確認して選んだ枠だけを削除する" do
      login_as(:teacher)
      remaining = schedule.lessons.create!(teacher: teacher, room: room, capacity: 1,
        starts_at: lesson.starts_at + 1.day, ends_at: lesson.ends_at + 1.day)
      get weekly_schedule_path(schedule)
      expect(response.body).to include("2026/12/28 08:00〜09:00", "この枠を削除する")
      delete path, params: { version: lesson.updated_at.iso8601(6) }
      expect(response).to redirect_to(weekly_schedule_path(schedule))
      expect(schedule.lessons.reload.sole).to eq(remaining)
    end

    it "他の先生が変更した枠を古い確認画面から削除できない" do
      login_as(:teacher)
      version = lesson.updated_at.iso8601(6)
      lesson.update!(capacity: 4, updated_at: 1.minute.from_now)
      delete path, params: { version: version }
      expect(response).to redirect_to(weekly_schedule_path(schedule))
      expect(lesson.reload.capacity).to eq(4)
    end

    it "公開後は削除ボタンを隠し、削除も拒否する" do
      login_as(:teacher)
      schedule.update!(published_at: Time.current)
      get weekly_schedule_path(schedule)
      expect(response.body).not_to include("この枠を削除する")
      delete path, params: { version: lesson.updated_at.iso8601(6) }
      expect(response).to have_http_status(:not_found)
      expect(Lesson.exists?(lesson.id)).to be(true)
    end

    it "他教室の枠はURLの時間割を変えても削除できない" do
      login_as(:teacher)
      foreign = other.weekly_schedules.create!(week_start_date: schedule.week_start_date)
      target = foreign.lessons.create!(teacher: make_user(other, :teacher), room: other.rooms.create!(name: "西室"),
        starts_at: lesson.starts_at, ends_at: lesson.ends_at, capacity: 1)
      [ foreign, schedule ].each do |week|
        delete weekly_schedule_lesson_path(week, target), params: { version: target.updated_at.iso8601(6) }
        expect(response).to have_http_status(:not_found)
      end
      expect(Lesson.exists?(target.id)).to be(true)
    end

    it "未ログイン時と予約者の削除を拒否する" do
      version = lesson.updated_at.iso8601(6)
      delete path, params: { version: version }
      expect(response).to redirect_to(new_session_path)
      login_as(:member)
      delete path, params: { version: version }
      expect(response).to have_http_status(:forbidden)
      expect(Lesson.exists?(lesson.id)).to be(true)
    end
  end
end
