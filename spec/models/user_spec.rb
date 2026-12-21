require "rails_helper"

RSpec.describe User, type: :model do
  let(:settings) { { weekly_limit: 2, reservation_day: 3, reservation_time: "20:00" } }
  let(:school) { School.create!(**settings, name: "東教室") }
  let(:attributes) do
    { school: school, name: "山田", email: "yamada@example.com", role: :member,
      password: "example123", password_confirmation: "example123" }
  end

  describe "新規登録" do
    %i[school name email role password password_confirmation].each do |field|
      it "#{field} が未入力の場合は登録できない" do
        user = described_class.new(attributes.except(field))
        expect(user).not_to be_valid
        expect(user.errors[field]).not_to be_empty
      end
    end

    it "メールアドレスの形式が不正な場合は登録できない" do
      user = described_class.new(attributes.merge(email: "invalid"))
      expect(user).not_to be_valid
      expect(user.errors.of_kind?(:email, :invalid)).to be(true)
    end

    it "パスワードが7文字以下の場合は登録できない" do
      user = described_class.new(attributes.merge(password: "1234567", password_confirmation: "1234567"))
      expect(user).not_to be_valid
      expect(user.errors.of_kind?(:password, :too_short)).to be(true)
    end
  end

  describe "権限" do
    it "先生として登録できる" do
      user = described_class.create!(attributes.merge(role: :teacher))
      expect(user.reload).to be_teacher
      expect(user).not_to be_member
    end

    it "予約者として登録できる" do
      user = described_class.create!(attributes)
      expect(user.reload).to be_member
      expect(user).not_to be_teacher
    end

    it "未定義の権限は指定できない" do
      expect { described_class.new(attributes.merge(role: :admin)) }.to raise_error(ArgumentError)
    end
  end

  describe "教室ごとのメールアドレスの一意性" do
    before { described_class.create!(attributes) }

    it "同じ教室では権限や大文字・小文字、前後の空白が違っても重複になる" do
      user = described_class.new(attributes.merge(role: :teacher, email: " YAMADA@example.com "))
      expect(user.save).to be(false)
      expect(user.errors.of_kind?(:email, :taken)).to be(true)
    end

    it "別の教室では同じメールアドレスで登録できる" do
      other = School.create!(**settings, name: "西教室")
      user = described_class.create!(attributes.merge(school: other))
      expect(user.reload.email).to eq("yamada@example.com")
    end
  end
end
