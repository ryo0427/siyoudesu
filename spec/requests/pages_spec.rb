require "rails_helper"

RSpec.describe "利用規約・プライバシーポリシー", type: :request do
  describe "GET /terms" do
    it "利用規約と、運営者への問い合わせ先が表示される" do
      get terms_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("利用規約", "禁止事項", "https://x.com/ryo___0427")
    end
  end

  describe "GET /privacy" do
    it "外部への送信先・Cookieの扱い・問い合わせ先が書かれている" do
      get privacy_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("プライバシーポリシー", "OpenAI", "Cookie", "https://x.com/ryo___0427")
    end

    it "ポリシーのとおり、入力した出来事をログに残さない設定になっている" do
      filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)

      expect(filter.filter("event_input" => { "content" => "休日に14時間寝た" }))
        .to eq("event_input" => { "content" => "[FILTERED]" })
    end
  end
end
