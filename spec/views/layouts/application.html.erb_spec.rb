require "rails_helper"

RSpec.describe "layouts/application", type: :view do
  it "ヘッダーとフッターを表示し、通知がない場合は通知欄を出さない" do
    render

    expect(rendered).to have_css("header a[href='/']", text: "レッスン予約")
    expect(rendered).to have_css("footer", text: "レッスン予約")
    expect(rendered).not_to have_css(".flash")
  end

  it "成功とエラーをそれぞれの通知欄に表示する" do
    flash.now[:notice] = "予約しました"
    flash.now[:alert] = "満席です"
    render

    expect(rendered).to have_css("main [role='status']", text: "予約しました")
    expect(rendered).to have_css("main [role='alert']", text: "満席です")
  end
end
