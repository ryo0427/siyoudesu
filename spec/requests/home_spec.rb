require "rails_helper"

RSpec.describe "トップページ", type: :request do
  describe "GET /" do
    it "サービス名と利用開始ボタンが表示される" do
      get root_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("仕様です。", "はじめる")
    end
  end
end
