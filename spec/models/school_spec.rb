require "rails_helper"

RSpec.describe School, type: :model do
  describe "#reservation_start_for" do
    let(:monday) { Date.new(2027, 1, 4) }
    let(:school) { described_class.new(reservation_time: "20:30") }

    it "月曜設定では年をまたいでも前週の月曜に受け付ける" do
      school.reservation_day = 1
      expect(school.reservation_start_for(monday)).to eq(Time.new(2026, 12, 28, 20, 30, 0, "+09:00"))
    end

    it "日曜設定では対象週の前日に受け付ける" do
      school.reservation_day = 0
      expect(school.reservation_start_for(monday)).to eq(Time.new(2027, 1, 3, 20, 30, 0, "+09:00"))
    end
  end
end
