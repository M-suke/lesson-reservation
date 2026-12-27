require "rails_helper"

RSpec.describe "教室開設から当日の参加者確認まで", type: :system do
  include ActiveSupport::Testing::TimeHelpers

  before do
    driven_by(:rack_test)
    travel_to Time.find_zone!("Tokyo").local(2026, 12, 27, 9)
  end

  def enter_account(email)
    fill_in "メールアドレス", with: email
    fill_in "パスワード（8文字以上・72バイト以内）", with: "example123"
    fill_in "パスワード（確認）", with: "example123"
  end

  def login(email)
    select "ドラム教室", from: "教室", exact: false
    fill_in "メールアドレス", with: email
    fill_in "パスワード", with: "example123"
    click_button "ログイン"
    expect(page).to have_text("ログインしました")
  end

  def open_school
    visit root_path
    click_link "スクール開設"
    fill_in "スクール名", with: "ドラム教室"
    fill_in "先生の氏名", with: "田中先生"
    enter_account("teacher@example.com")
    click_button "スクールを開設する"
    click_link "ログイン"
    login("teacher@example.com")
    click_link "教室設定を確認する"
    click_link "レッスン会場を登録する"
    fill_in "会場名", with: "A室"
    click_button "会場を登録する"
    expect(page).to have_css("li", text: "A室")
    click_link "教室設定に戻る"
    click_link "先生用メニューに戻る"
  end

  def publish_lesson
    click_link "週間時間割を作成・確認する"
    expect(page).to have_field("週の開始日（月曜日）", with: "2026-12-28")
    click_button "下書きを作成する"
    first(:link, "レッスン枠を追加").click
    select "2026-12-28", from: "日付"
    fill_in "開始", with: "16:00"
    fill_in "終了", with: "17:00"
    select "田中先生", from: "担当講師"
    select "A室", from: "会場"
    fill_in "定員（人）", with: "2"
    click_button "レッスン枠を登録する"
    find("summary", text: "公開前に確認する").click
    click_button "この週を公開する"
    expect(page).to have_text("時間割を公開しました")
    click_link "時間割一覧に戻る"
    click_link "先生用メニューに戻る"
  end

  def register_family
    click_link "先生・予約者を招待する"
    select "予約者", from: "役割"
    click_button "招待URLを発行する"
    invitation = find_field("招待URL").value
    click_button "ログアウト"
    visit invitation
    fill_in "氏名", with: "佐藤春"
    enter_account("family@example.com")
    click_button "登録する"
    login("family@example.com")
    click_link "受講者を登録する"
    %w[佐藤春 佐藤空].each do |name|
      fill_in "受講者の氏名", with: name
      click_button "登録する"
      expect(page).to have_css("li", text: name)
    end
    click_link "予約者用メニューに戻る"
  end

  def reserve_for(name)
    select name, from: "予約する受講者"
    click_button "選択する"
    click_link "公開された時間割を見る"
    click_link "2026-12-28（月）〜2027-01-03（日）"
    click_button "予約内容を確認する"
    expect(page).to have_text("受講者：#{name}")
    expect(page).to have_text("2026/12/28 16:00〜17:00")
    click_button "予約を確定する"
    expect(page).to have_text("#{name}さんの予約を確定しました")
  end

  it "親子で同じ枠を予約し、親だけ取り消すと先生の名簿には子どもだけが残る" do
    open_school
    publish_lesson
    register_family
    reserve_for("佐藤春")
    expect(page).to have_text("残席：1人")
    click_link "受講者を変更する"
    reserve_for("佐藤空")
    expect(page).to have_text("満席")

    click_link "予約一覧を見る"
    within("article", text: "佐藤春") do
      find("summary", text: "キャンセルの確認").click
      click_button "キャンセルを確定する"
    end
    expect(page).to have_no_css("article", text: "佐藤春")
    expect(page).to have_css("article", text: "佐藤空")
    click_button "ログアウト"

    travel_to Time.find_zone!("Tokyo").local(2026, 12, 28, 9)
    login("teacher@example.com")
    click_link "今日の参加者を見る"
    within("article", text: "16:00〜17:00") do
      expect(page).to have_text("参加者：1人")
      expect(page).to have_css("li", count: 1, exact_text: "佐藤空")
      expect(page).to have_no_text("佐藤春")
    end
  end
end
