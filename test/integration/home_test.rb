require "test_helper"

class HomeTest < ActionDispatch::IntegrationTest
  test "visitors can see the lesson overview and both entry points" do
    get root_path
    assert_response :success
    assert_select "main h1", "今週は、いつ通う？"
    assert_select "main a[href=?]", new_session_path, "ログイン"
    assert_select "main a[href=?]", new_school_path, "スクール開設"
  end
end
