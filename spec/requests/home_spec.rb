require "rails_helper"

RSpec.describe "トップページ", type: :request do
  it "ログイン前でも予約サービスの案内を確認できる" do
    get root_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("今週は、いつ通う？")
  end
end
