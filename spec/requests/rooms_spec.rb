require "rails_helper"

RSpec.describe "会場登録", type: :request do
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

  it "先生が所属教室に複数の会場を登録でき、他教室の会場は表示しない" do
    other.rooms.create!(name: "A室")
    other.rooms.create!(name: "西専用")
    login_as(:teacher)
    get school_path(school)
    expect(response.body).to include(new_room_path)
    get new_room_path
    expect(response.body).to include("まだ会場がありません")
    %w[A室 B室].each do |name|
      post rooms_path, params: { room: { name: name, school_id: other.id } }
      expect(response).to redirect_to(new_room_path)
    end
    follow_redirect!
    expect(response.body).to include("A室", "B室")
    expect(response.body).not_to include("西専用")
    expect(school.rooms.pluck(:name)).to match_array(%w[A室 B室])
  end

  it "同じ教室での重複や空白を拒否する" do
    login_as(:teacher)
    school.rooms.create!(name: "A室")
    post rooms_path, params: { room: { name: " A室 " } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("すでに登録されています")
    post rooms_path, params: { room: { name: "  " } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(school.rooms.count).to eq(1)
  end

  it "DBでも教室と会場名の重複を拒否する" do
    room = school.rooms.create!(name: "A室")
    expect { room.dup.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "未ログインの利用者と予約者は閲覧も登録もできない" do
    get new_room_path
    expect(response).to redirect_to(new_session_path)
    post rooms_path, params: { room: { name: "A室" } }
    expect(response).to redirect_to(new_session_path)
    login_as(:member)
    get new_room_path
    expect(response).to have_http_status(:forbidden)
    post rooms_path, params: { room: { name: "A室" } }
    expect(response).to have_http_status(:forbidden)
    expect(Room.count).to eq(0)
  end
end
