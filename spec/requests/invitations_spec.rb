require "rails_helper"

RSpec.describe "招待URLの発行", type: :request do
  let(:settings) { { weekly_limit: 2, reservation_day: 3, reservation_time: "20:00" } }
  let(:school) { School.create!(**settings, name: "東教室") }
  let(:other) { School.create!(**settings, name: "西教室") }

  def login_as(role)
    user = school.users.create!(name: "テスト", email: "test@example.com", role: role,
                                password: "example123", password_confirmation: "example123")
    post session_path, params: { session: { school_id: school.id, email: user.email, password: "example123" } }
    expect(response).to redirect_to(root_path)
  end

  %w[teacher member].each do |role|
    it "先生は自分の教室に限り #{role} 用の招待を発行できる" do
      login_as(:teacher)
      get new_invitation_path
      expect(response).to have_http_status(:ok)
      expect {
        post invitations_path, params: { invitation: { role: role, school_id: other.id, expires_at: 1.year.from_now } }
      }.to change(Invitation, :count).by(1)
      expect(response).to have_http_status(:created)
      url = Nokogiri::HTML(response.body).at_css("#invitation_url")["value"]
      token = Rack::Utils.parse_query(URI.parse(url).query).fetch("token")
      expect(token).to be_present
      invitation = Invitation.last
      expect(invitation).to have_attributes(school: school, role: role, used_at: nil,
                                            token_digest: Digest::SHA256.hexdigest(token))
      expect(invitation.expires_at).to be_within(10.seconds).of(7.days.from_now)
    end
  end

  it "先生でも未定義の権限は発行できない" do
    login_as(:teacher)
    expect {
      post invitations_path, params: { invitation: { role: "admin" } }
    }.not_to change(Invitation, :count)
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "予約者は発行画面を開けず、直接送信しても発行できない" do
    login_as(:member)
    get new_invitation_path
    expect(response).to have_http_status(:forbidden)
    expect {
      post invitations_path, params: { invitation: { role: "teacher" } }
    }.not_to change(Invitation, :count)
    expect(response).to have_http_status(:forbidden)
  end

  it "未ログインの場合はログイン画面へ戻す" do
    get new_invitation_path
    expect(response).to redirect_to(new_session_path)
    expect {
      post invitations_path, params: { invitation: { role: "member" } }
    }.not_to change(Invitation, :count)
    expect(response).to redirect_to(new_session_path)
  end
end
