require "rails_helper"
require "timeout"

RSpec.describe Reservation, type: :model do
  # 別接続の両方から準備したデータが見えるようにする。
  self.use_transactional_tests = false

  let(:school) { School.create!(name: "同時予約", weekly_limit: 1, reservation_day: 3, reservation_time: "20:00") }
  let(:member) { account(:member) }
  let(:teacher) { account(:teacher) }
  let(:room) { school.rooms.create!(name: "A室") }
  let(:student) { member.students.create!(name: "本人") }
  let(:week) do
    school.weekly_schedules.create!(week_start_date: Date.current.next_week,
      published_at: 2.hours.ago, reservation_starts_at: 1.hour.ago)
  end

  def account(role)
    school.users.create!(name: role.to_s, role: role, email: "#{role}@example.com",
      password: "example123", password_confirmation: "example123")
  end

  def slot(offset)
    start = week.week_start_date.in_time_zone("Tokyo") + offset.days + 13.hours
    week.lessons.create!(teacher: teacher, room: room, starts_at: start, ends_at: start + 1.hour, capacity: 1)
  end

  after do
    students = Student.where(user_id: school.users.select(:id))
    Reservation.where(student_id: students.select(:id)).delete_all
    students.delete_all
    Lesson.where(weekly_schedule_id: school.weekly_schedules.select(:id)).delete_all
    WeeklySchedule.where(school_id: school.id).delete_all
    Room.where(school_id: school.id).delete_all
    User.where(school_id: school.id).delete_all
    school.destroy!
  end

  def compete(*pairs)
    ready = Queue.new
    gate = Queue.new
    threads = pairs.map do |person, lesson|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          participant = Student.find(person.id)
          target = Lesson.find(lesson.id)
          ready << true
          gate.pop
          Reservation.book(participant, target)
        end
      end
    end
    begin
      Timeout.timeout(10) { pairs.size.times { ready.pop } }
    ensure
      gate.close
      threads.each(&:join)
    end
    threads.map(&:value)
  end

  it "最後の1席は2人のうち1人だけが予約できる" do
    target = slot(0)
    child = member.students.create!(name: "子")
    expect(compete([ student, target ], [ child, target ])).to contain_exactly(:booked, :full)
    expect(target.reservations.count).to eq(1)
  end

  it "残り1回の受講者が別枠に同時に申し込んでも1件だけ保存する" do
    expect(compete([ student, slot(0) ], [ student, slot(1) ])).to contain_exactly(:booked, :limit)
    expect(student.reservations.count).to eq(1)
  end
end
