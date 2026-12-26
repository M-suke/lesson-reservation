require "rails_helper"

RSpec.describe "招待URLからの登録", type: :request do
  let(:school) { School.create!(name: "東教室", weekly_limit: 2, reservation_day: 3, reservation_time: "20:00") }
  let(:role) { :member }
  let(:issued) { Invitation.issue!(school: school, role: role) }
  let(:invitation) { issued.first }
  let(:token) { issued.last }
  let(:attributes) do
    { name: "山田", email: "new@example.com", password: "example123", password_confirmation: "example123" }
  end

  def register(fields = attributes)
    post join_path, params: { token: token, user: fields }
  end

  it "招待先を表示し、送信値で所属教室や役割を変更できない" do
    get join_path(token: token)
    expect(response.body).to include("東教室", "予約者")
    expect(invitation.reload.used_at).to be_nil
    expect { register(attributes.merge(school_id: -1, role: "teacher")) }.to change(User, :count).by(1)
    expect(response).to redirect_to(new_session_path)
    expect(User.find_by!(email: attributes[:email])).to have_attributes(school: school, role: "member")
    expect(invitation.reload.used_at).to be_present
  end

  context "先生用の招待" do
    let(:role) { :teacher }

    it "登録後にログインし、同じ教室の招待を発行できる" do
      register
      post session_path, params: { session: attributes.slice(:email, :password).merge(school_id: school.id) }
      expect {
        post invitations_path, params: { invitation: { role: "member" } }
      }.to change(Invitation, :count).by(1)
      expect(Invitation.last.school).to eq(school)
    end
  end

  it "入力ミスでは招待を消費せず、修正後に登録できる" do
    expect { register(attributes.merge(password_confirmation: "wrong")) }.not_to change(User, :count)
    expect(response).to have_http_status(:unprocessable_content)
    expect(invitation.reload.used_at).to be_nil
    expect { register }.to change(User, :count).by(1)
  end

  def expect_unavailable_invitation(fields)
    original = invitation.reload.attributes
    get join_path(token: token)
    expect(response).to have_http_status(:gone)
    expect(response.body).not_to include(school.name)
    expect { register(fields) }.not_to change(User, :count)
    expect(response).to have_http_status(:gone)
    expect(invitation.reload.attributes).to eq(original)
  end

  it "使用済みURLでは別のアドレスでも登録できない" do
    register
    expect(response).to redirect_to(new_session_path)
    expect_unavailable_invitation(attributes.merge(email: "other@example.com"))
  end

  it "フォーム表示後に期限を過ぎても登録できない" do
    get join_path(token: token)
    expect(response).to have_http_status(:ok)
    invitation.update!(expires_at: 1.minute.ago)
    expect_unavailable_invitation(attributes)
  end

  it "無効なトークンでは登録画面を表示しない" do
    get join_path(token: "unknown")
    expect(response).to have_http_status(:gone)
  end
end
